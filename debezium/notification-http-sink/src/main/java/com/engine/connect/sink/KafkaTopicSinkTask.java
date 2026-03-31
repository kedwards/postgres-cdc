package com.engine.connect.sink;

import org.apache.kafka.clients.producer.KafkaProducer;
import org.apache.kafka.clients.producer.ProducerConfig;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.serialization.StringSerializer;
import org.apache.kafka.connect.errors.ConnectException;
import org.apache.kafka.connect.sink.SinkRecord;
import org.apache.kafka.connect.sink.SinkTask;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.util.Collection;
import java.util.Map;
import java.util.Properties;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class KafkaTopicSinkTask extends SinkTask {

  private static final Logger log = LoggerFactory.getLogger(KafkaTopicSinkTask.class);

  // Matches topics/{topic-name}/records anywhere in the EndPoint value
  // Handles both full URLs (http://host/v3/clusters/x/topics/foo/records)
  // and partial paths (topics/foo/records)
  private static final Pattern TOPIC_PATTERN = Pattern.compile("/?topics/([^/?]+)/records");

  static final String BOOTSTRAP_SERVERS_CONFIG = "kafka.bootstrap.servers";
  static final String FALLBACK_TOPIC_CONFIG    = "kafka.topic.fallback";

  private KafkaProducer<String, String> producer;
  private String fallbackTopic;

  @Override
  public String version() {
    return "1.0.0";
  }

  @Override
  public void start(Map<String, String> props) {
    String bootstrapServers = props.getOrDefault(BOOTSTRAP_SERVERS_CONFIG, "kafka:29092");
    fallbackTopic = props.get(FALLBACK_TOPIC_CONFIG);

    Properties producerProps = new Properties();
    producerProps.put(ProducerConfig.BOOTSTRAP_SERVERS_CONFIG, bootstrapServers);
    producerProps.put(ProducerConfig.KEY_SERIALIZER_CLASS_CONFIG, StringSerializer.class.getName());
    producerProps.put(ProducerConfig.VALUE_SERIALIZER_CLASS_CONFIG, StringSerializer.class.getName());
    producerProps.put(ProducerConfig.ACKS_CONFIG, "all");

    producer = new KafkaProducer<>(producerProps);
    log.info("KafkaTopicSinkTask started, producing to bootstrap={}", bootstrapServers);
  }

  @Override
  public void put(Collection<SinkRecord> records) {
    for (SinkRecord record : records) {
      if (record.value() == null) continue;
      if (!(record.value() instanceof Map)) {
        log.warn("Skipping non-Map record at offset {}", record.kafkaOffset());
        continue;
      }

      Map<?, ?> value   = (Map<?, ?>) record.value();
      String endpoint   = getString(value, "EndPoint");
      String content    = getString(value, "Content");
      String targetTopic = extractTopic(endpoint);

      if (targetTopic == null) {
        if (fallbackTopic != null) {
          log.warn("Could not parse topic from EndPoint '{}', using fallback '{}'", endpoint, fallbackTopic);
          targetTopic = fallbackTopic;
        } else {
          log.warn("Could not parse topic from EndPoint '{}', skipping offset={}", endpoint, record.kafkaOffset());
          continue;
        }
      }

      log.info("Producing to topic '{}' from EndPoint '{}' (source offset={})", targetTopic, endpoint, record.kafkaOffset());

      try {
        producer.send(new ProducerRecord<>(targetTopic, content)).get();
      } catch (Exception e) {
        throw new ConnectException("Failed to produce to topic '" + targetTopic + "'", e);
      }
    }
  }

  // Extracts the topic name from a Confluent REST proxy URL:
  //   http://host:port/v3/clusters/{cluster}/topics/{topic}/records  →  {topic}
  private String extractTopic(String endpoint) {
    if (endpoint == null || endpoint.isBlank()) return null;
    Matcher m = TOPIC_PATTERN.matcher(endpoint);
    return m.find() ? m.group(1) : null;
  }

  private String getString(Map<?, ?> map, String key) {
    Object val = map.get(key);
    return val != null ? val.toString() : null;
  }

  @Override
  public void stop() {
    if (producer != null) {
      producer.close();
    }
  }
}

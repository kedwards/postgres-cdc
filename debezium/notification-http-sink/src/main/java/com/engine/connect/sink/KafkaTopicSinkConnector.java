package com.engine.connect.sink;

import org.apache.kafka.common.config.ConfigDef;
import org.apache.kafka.connect.connector.Task;
import org.apache.kafka.connect.sink.SinkConnector;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public class KafkaTopicSinkConnector extends SinkConnector {

  private Map<String, String> config;

  @Override
  public String version() {
    return "1.0.0";
  }

  @Override
  public void start(Map<String, String> props) {
    this.config = props;
  }

  @Override
  public Class<? extends Task> taskClass() {
    return KafkaTopicSinkTask.class;
  }

  @Override
  public List<Map<String, String>> taskConfigs(int maxTasks) {
    List<Map<String, String>> configs = new ArrayList<>();
    configs.add(config);
    return configs;
  }

  @Override
  public void stop() {}

  @Override
  public ConfigDef config() {
    return new ConfigDef()
      .define(
        KafkaTopicSinkTask.BOOTSTRAP_SERVERS_CONFIG,
        ConfigDef.Type.STRING,
        "kafka:29092",
        ConfigDef.Importance.HIGH,
        "Kafka bootstrap servers to produce to"
      )
      .define(
        KafkaTopicSinkTask.FALLBACK_TOPIC_CONFIG,
        ConfigDef.Type.STRING,
        null,
        ConfigDef.Importance.LOW,
        "Topic to use when no topic can be parsed from EndPoint URL. If unset, unparseable records are skipped."
      );
  }
}

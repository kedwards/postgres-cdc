package com.engine.connect.sink;

import org.apache.kafka.connect.errors.ConnectException;
import org.apache.kafka.connect.sink.SinkRecord;
import org.apache.kafka.connect.sink.SinkTask;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Collection;
import java.util.List;
import java.util.Map;

public class HttpNotificationSinkTask extends SinkTask {

  private static final Logger log = LoggerFactory.getLogger(HttpNotificationSinkTask.class);

  static final String HTTP_TIMEOUT_SECONDS_CONFIG = "http.timeout.seconds";

  private HttpClient httpClient;
  private int timeoutSeconds;

  @Override
  public String version() {
    return "1.0.0";
  }

  @Override
  public void start(Map<String, String> props) {
    timeoutSeconds = Integer.parseInt(props.getOrDefault(HTTP_TIMEOUT_SECONDS_CONFIG, "30"));
    httpClient = HttpClient.newBuilder()
      .connectTimeout(Duration.ofSeconds(timeoutSeconds))
      .followRedirects(HttpClient.Redirect.NORMAL)
      .build();
  }

  @Override
  public void put(Collection<SinkRecord> records) {
    for (SinkRecord record : records) {
      if (record.value() == null) continue;
      if (!(record.value() instanceof Map)) {
        log.warn("Skipping record with non-Map value type: {}", record.value().getClass());
        continue;
      }

      Map<?, ?> value = (Map<?, ?>) record.value();

      String endpoint = getString(value, "EndPoint");
      String method   = mapMethod(getString(value, "Method"));
      String content  = getString(value, "Content");
      Object headers  = value.get("Headers");

      if (endpoint == null || endpoint.isBlank()) {
        log.warn("Skipping record with missing or blank EndPoint — topic={} partition={} offset={}",
            record.topic(), record.kafkaPartition(), record.kafkaOffset());
        continue;
      }

      log.info("Sending {} {} (topic={} offset={})", method, endpoint, record.topic(), record.kafkaOffset());

      try {
        HttpRequest.Builder builder = HttpRequest.newBuilder()
          .uri(URI.create(endpoint))
          .timeout(Duration.ofSeconds(timeoutSeconds));

        addHeaders(builder, headers, method);
        setMethod(builder, method, content);

        HttpResponse<String> response = httpClient.send(builder.build(), HttpResponse.BodyHandlers.ofString());

        if (response.statusCode() < 200 || response.statusCode() >= 300) {
          throw new ConnectException(String.format(
                "%s %s returned HTTP %d: %s", method, endpoint, response.statusCode(), response.body()
                ));
        }

        log.info("{} {} responded HTTP {}", method, endpoint, response.statusCode());

      } catch (ConnectException e) {
        throw e;
      } catch (Exception e) {
        throw new ConnectException("Failed to send " + method + " " + endpoint, e);
      }
    }
  }

  private void addHeaders(HttpRequest.Builder builder, Object headers, String method) {
    if (!(headers instanceof List)) return;

    for (Object h : (List<?>) headers) {
      if (h == null) continue;
      String header = h.toString();
      int colon = header.indexOf(':');
      if (colon <= 0) continue;

      String name  = header.substring(0, colon).trim();
      String value = header.substring(colon + 1).trim();

      // GET/DELETE have no body — skip Content-Type to avoid sending one
      if ("Content-Type".equalsIgnoreCase(name) && (method.equals("GET") || method.equals("DELETE"))) {
        continue;
      }

      builder.header(name, value);
    }
  }

  private void setMethod(HttpRequest.Builder builder, String method, String content) {
    String body = content != null ? content : "";
    switch (method) {
      case "POST"   -> builder.POST(HttpRequest.BodyPublishers.ofString(body));
      case "PUT"    -> builder.PUT(HttpRequest.BodyPublishers.ofString(body));
      case "PATCH"  -> builder.method("PATCH", HttpRequest.BodyPublishers.ofString(body));
      case "DELETE" -> builder.DELETE();
        default       -> builder.GET();
    }
  }

  private String mapMethod(String method) {
    if (method == null) return "GET";
    return switch (method) {
      case "HttpPost"   -> "POST";
      case "HttpPut"    -> "PUT";
      case "HttpPatch"  -> "PATCH";
      case "HttpDelete" -> "DELETE";
       default           -> "GET";
    };
  }

  private String getString(Map<?, ?> map, String key) {
    Object val = map.get(key);
    return val != null ? val.toString() : null;
  }

  @Override
  public void stop() {}
}

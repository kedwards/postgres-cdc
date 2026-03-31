package com.engine.connect.sink;

import org.apache.kafka.common.config.ConfigDef;
import org.apache.kafka.connect.connector.Task;
import org.apache.kafka.connect.sink.SinkConnector;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public class HttpNotificationSinkConnector extends SinkConnector {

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
    return HttpNotificationSinkTask.class;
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
          HttpNotificationSinkTask.HTTP_TIMEOUT_SECONDS_CONFIG,
          ConfigDef.Type.INT,
          30,
          ConfigDef.Importance.LOW,
          "HTTP request timeout in seconds"
          );
  }
}

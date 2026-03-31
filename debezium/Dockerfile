FROM maven:3.9-eclipse-temurin-17 AS builder

WORKDIR /build
COPY notification-http-sink/pom.xml .
COPY notification-http-sink/src ./src

RUN mvn -B -q package -DskipTests

FROM debezium/connect:2.7.3.Final

USER root

COPY --from=builder /build/target/notification-http-sink-1.0.0.jar \
   /kafka/connect/notification-http-sink/notification-http-sink-1.0.0.jar

USER 1001


# Stage 1: Build the Spring Boot application
FROM eclipse-temurin:21-jdk AS build

WORKDIR /app

# Copy Maven wrapper and project configuration
COPY .mvn/ .mvn/
COPY mvnw pom.xml ./

# Make Maven wrapper executable and download dependencies
RUN chmod +x mvnw
RUN ./mvnw -B dependency:go-offline

# Copy application source code
COPY src ./src

# Build the executable Spring Boot JAR
RUN ./mvnw -B clean package -DskipTests


# Stage 2: Run the application
FROM eclipse-temurin:21-jre

WORKDIR /app

COPY --from=build /app/target/library-backend-0.0.1-SNAPSHOT.jar app.jar

# Render's default web service port
EXPOSE 10000

# Start Spring Boot
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=65.0", "-jar", "app.jar"]

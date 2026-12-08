#include <ESP8266WiFi.h>
#include <ESP8266HTTPClient.h>
#include <DHT.h>

// =====================================
// KRISHI MITRA - ESP8266 SENSOR SYSTEM
// =====================================

// WiFi credentials
const char* ssid = "Jay Shree Ram";
const char* password = "Aman@8888----";

// Backend server (your PC's IP)
const char* serverUrl = "http://10.36.192.183:8000/api/sensor-data";

// Sensor pins
#define SOIL_PIN A0
#define DHT_PIN D1
#define IR_PIN D2
#define TRIG_PIN D6
#define ECHO_PIN D7

// DHT configuration
#define DHT_TYPE DHT11
DHT dht(DHT_PIN, DHT_TYPE);

// IR module configuration
#define IR_ACTIVE LOW

// Soil calibration values
const int DRY_VALUE = 850;
const int WET_VALUE = 350;

// WiFiClient and HTTPClient
WiFiClient wifiClient;
HTTPClient http;

float readDistance() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  unsigned long duration = pulseIn(ECHO_PIN, HIGH, 30000);
  if (duration == 0) return -1;
  return duration * 0.0343 / 2;
}

int readSoil() {
  long total = 0;
  for (int i = 0; i < 10; i++) {
    total += analogRead(SOIL_PIN);
    delay(10);
  }
  return total / 10;
}

void setup() {
  Serial.begin(115200);
  pinMode(IR_PIN, INPUT);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  digitalWrite(TRIG_PIN, LOW);
  dht.begin();

  // Connect to WiFi
  Serial.println();
  Serial.println("Connecting to WiFi...");
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nWiFi Connected!");
  Serial.print("IP Address: ");
  Serial.println(WiFi.localIP());

  Serial.println("================================");
  Serial.println("     KRISHI MITRA SYSTEM READY");
  Serial.println("================================");
}

void loop() {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("WiFi disconnected, reconnecting...");
    WiFi.reconnect();
    delay(5000);
    return;
  }

  // 1. SOIL MOISTURE
  int soilRaw = readSoil();
  int soilPercent = map(soilRaw, DRY_VALUE, WET_VALUE, 0, 100);
  soilPercent = constrain(soilPercent, 0, 100);

  // 2. TEMPERATURE AND HUMIDITY
  float temperature = dht.readTemperature();
  float humidity = dht.readHumidity();

  // 3. IR OBSTACLE SENSOR
  int irState = digitalRead(IR_PIN);
  bool obstacleDetected = (irState == IR_ACTIVE);

  // 4. ULTRASONIC SENSOR
  float distance = readDistance();

  // =================================
  // SEND DATA TO BACKEND
  // =================================
  if (http.begin(wifiClient, serverUrl)) {
    http.addHeader("Content-Type", "application/json");
    
    String json = "{";
    json += "\"soil_raw\":" + String(soilRaw) + ",";
    json += "\"soil_percent\":" + String(soilPercent) + ",";
    json += "\"temperature\":" + String(isnan(temperature) ? 0 : temperature) + ",";
    json += "\"humidity\":" + String(isnan(humidity) ? 0 : humidity) + ",";
    json += "\"obstacle_detected\":" + String(obstacleDetected ? "true" : "false") + ",";
    json += "\"distance_cm\":" + String(distance < 0 ? -1 : distance);
    json += "}";
    
    int httpCode = http.POST(json);
    if (httpCode > 0) {
      Serial.println("[HTTP] Data sent successfully, code: " + String(httpCode));
    } else {
      Serial.println("[HTTP] Error: " + http.errorToString(httpCode));
    }
    http.end();
  }

  // =================================
  // SERIAL MONITOR OUTPUT
  // =================================
  Serial.println();
  Serial.println("========== KRISHI MITRA ==========");
  Serial.println("\n[ SOIL MONITORING ]");
  Serial.print("Raw Value: "); Serial.println(soilRaw);
  Serial.print("Soil Moisture: "); Serial.print(soilPercent); Serial.println("%");
  
  Serial.println("\n[ WEATHER MONITORING ]");
  if (isnan(temperature) || isnan(humidity)) {
    Serial.println("DHT11 Error: Check wiring");
  } else {
    Serial.print("Temperature: "); Serial.print(temperature); Serial.println(" C");
    Serial.print("Humidity: "); Serial.print(humidity); Serial.println(" %");
  }
  
  Serial.println("\n[ IR OBJECT DETECTION ]");
  Serial.println(obstacleDetected ? "WARNING: OBJECT DETECTED!" : "Area Clear");
  
  Serial.println("\n[ ULTRASONIC DISTANCE ]");
  Serial.println(distance < 0 ? "No Echo / Out of Range" : "Distance: " + String(distance) + " cm");
  
  Serial.println("==================================");

  delay(2000);
}

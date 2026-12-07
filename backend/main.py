"""
LiveKit Token Server - KrishiMitra Backend

Generates LiveKit access tokens for video calls between farmers and experts.
Run with: uvicorn main:app --host 0.0.0.0 --port 8000
"""

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from livekit import api
from dotenv import load_dotenv
import os
from datetime import datetime
from typing import List, Optional

# Load environment variables from .env file
load_dotenv()

app = FastAPI(title="KrishiMitra Backend")

# Get LiveKit credentials from environment
LIVEKIT_API_KEY = os.getenv("LIVEKIT_API_KEY")
LIVEKIT_API_SECRET = os.getenv("LIVEKIT_API_SECRET")
LIVEKIT_URL = os.getenv("LIVEKIT_URL", "wss://your-livekit-server.livekit.cloud")

if not LIVEKIT_API_KEY or not LIVEKIT_API_SECRET:
    print("WARNING: LIVEKIT_API_KEY or LIVEKIT_API_SECRET not set in .env")


# ============================================================
# LIVEKIT TOKEN ENDPOINTS
# ============================================================

class TokenRequest(BaseModel):
    identity: str
    name: str = "Farmer"
    room: str = "krishimitra-call"


@app.get("/")
async def root():
    return {
        "service": "KrishiMitra Backend",
        "status": "running",
        "endpoints": ["/token", "/health", "/api/sensor-data"],
    }


@app.get("/health")
async def health():
    return {"status": "healthy"}


@app.post("/token")
async def generate_token(req: TokenRequest):
    """
    Generate a LiveKit access token for video calls.
    """
    try:
        if not LIVEKIT_API_KEY or not LIVEKIT_API_SECRET:
            raise HTTPException(
                status_code=500,
                detail="LiveKit API key not configured on server",
            )

        token = (
            api.AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET)
            .with_identity(req.identity)
            .with_name(req.name)
            .with_grants(
                api.VideoGrants(
                    room=req.room,
                    room_join=True,
                    can_publish=True,
                    can_subscribe=True,
                    can_publish_data=True,
                )
            )
        )

        jwt_token = token.to_jwt()

        return {
            "url": LIVEKIT_URL,
            "token": jwt_token,
            "room": req.room,
            "identity": req.identity,
        }

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@app.get("/healthz")
async def healthz():
    """Kubernetes-style health check"""
    return {"status": "ok"}


# ============================================================
# SENSOR DATA ENDPOINTS (ESP8266 -> Backend -> Flutter App)
# ============================================================

class SensorData(BaseModel):
    soil_raw: int
    soil_percent: int
    temperature: float
    humidity: float
    obstacle_detected: bool
    distance_cm: float


class SensorReading(BaseModel):
    id: int
    soil_raw: int
    soil_percent: int
    temperature: float
    humidity: float
    obstacle_detected: bool
    distance_cm: float
    timestamp: str


# In-memory storage for sensor readings
sensor_readings: List[SensorReading] = []
reading_counter = 0


@app.post("/api/sensor-data")
async def receive_sensor_data(data: SensorData):
    """
    Receive sensor data from ESP8266.
    ESP8266 POSTs sensor readings here every 2 seconds.
    """
    global reading_counter
    reading_counter += 1
    reading = SensorReading(
        id=reading_counter,
        soil_raw=data.soil_raw,
        soil_percent=data.soil_percent,
        temperature=data.temperature,
        humidity=data.humidity,
        obstacle_detected=data.obstacle_detected,
        distance_cm=data.distance_cm,
        timestamp=datetime.now().isoformat(),
    )
    sensor_readings.append(reading)
    # Keep only last 100 readings
    if len(sensor_readings) > 100:
        sensor_readings.pop(0)
    return {"status": "success", "id": reading_counter}


@app.get("/api/sensor-data/latest")
async def get_latest_sensor_data():
    """
    Get the latest sensor reading.
    Flutter app calls this to display on the dashboard.
    """
    if not sensor_readings:
        return {"error": "No data available"}
    return sensor_readings[-1]


@app.get("/api/sensor-data/history")
async def get_sensor_history(limit: int = 10):
    """
    Get historical sensor readings.
    """
    return sensor_readings[-limit:]


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8000)

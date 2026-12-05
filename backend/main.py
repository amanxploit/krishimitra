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

# Load environment variables from .env file
load_dotenv()

app = FastAPI(title="KrishiMitra LiveKit Token Service")

# Get LiveKit credentials from environment
LIVEKIT_API_KEY = os.getenv("LIVEKIT_API_KEY")
LIVEKIT_API_SECRET = os.getenv("LIVEKIT_API_SECRET")
LIVEKIT_URL = os.getenv("LIVEKIT_URL", "wss://your-livekit-server.livekit.cloud")

if not LIVEKIT_API_KEY or not LIVEKIT_API_SECRET:
    print("WARNING: LIVEKIT_API_KEY or LIVEKIT_API_SECRET not set in .env")


class TokenRequest(BaseModel):
    identity: str
    name: str = "Farmer"
    room: str = "krishimitra-call"


@app.get("/")
async def root():
    return {
        "service": "KrishiMitra LiveKit Token Service",
        "status": "running",
        "endpoints": ["/token", "/health"],
    }


@app.get("/health")
async def health():
    return {"status": "healthy"}


@app.post("/token")
async def generate_token(req: TokenRequest):
    """
    Generate a LiveKit access token for video calls.
    
    Returns:
        - url: LiveKit server URL
        - token: JWT token for authentication
        - room: Room name
    """
    try:
        if not LIVEKIT_API_KEY or not LIVEKIT_API_SECRET:
            raise HTTPException(
                status_code=500,
                detail="LiveKit API key not configured on server",
            )

        # Create access token with grants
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


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8000)

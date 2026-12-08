import os, json, urllib.request, urllib.error
from dotenv import load_dotenv

load_dotenv(".env")
body = json.dumps({
    "model": "canopylabs/orpheus-v1-english",
    "input": "Hello farmer, how can I help you?",
    "voice": "autumn",
    "response_format": "wav",
}).encode()
req = urllib.request.Request(
    "https://api.groq.com/openai/v1/audio/speech",
    data=body,
    headers={
        "Authorization": f"Bearer {os.getenv('GROQ_API_KEY')}",
        "Content-Type": "application/json",
        "User-Agent": "Mozilla/5.0",
    },
)
try:
    data = urllib.request.urlopen(req).read()
    open("test.wav", "wb").write(data)
    print("OK, saved test.wav", len(data), "bytes")
except urllib.error.HTTPError as e:
    print(e.code, e.read().decode())
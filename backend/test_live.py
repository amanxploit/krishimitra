import asyncio, os
from dotenv import load_dotenv
from google import genai

load_dotenv(".env")
client = genai.Client(api_key=os.getenv("GOOGLE_API_KEY"))

MODELS = [
    "gemini-3.8-live",
    "gemini-2.5-flash-native-audio-latest",
    "gemini-3.1-flash-live-preview",
    "gemini-2.5-flash-native-audio-preview-12-2025",
    "gemini-4-live",
]

async def try_model(m):
    try:
        async with client.aio.live.connect(
            model=m, config={"response_modalities": ["AUDIO"]}
        ):
            print("OK   ", m)
    except Exception as e:
        print("FAIL ", m, "->", str(e)[:120])

async def main():
    for m in MODELS:
        await try_model(m)

asyncio.run(main())
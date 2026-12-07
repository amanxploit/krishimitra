import logging
import os
import asyncio
from dotenv import load_dotenv

from livekit import agents, rtc, api
from livekit.agents import JobContext, cli

logger = logging.getLogger("agent-krishimitra-call")

load_dotenv(".env")

LIVEKIT_URL = os.getenv("LIVEKIT_URL", "wss://your-livekit-server.livekit.cloud")
LIVEKIT_API_KEY = os.getenv("LIVEKIT_API_KEY")
LIVEKIT_API_SECRET = os.getenv("LIVEKIT_API_SECRET")


async def entrypoint(ctx: JobContext):
    """Simple agent that connects to LiveKit room and responds to messages."""
    await ctx.connect()

    logger.info(f"Agent connected to room: {ctx.room.name}")

    # Greet the farmer when they join
    await ctx.room.local_participant.set_metadata(
        '{"name": "KrishiMitra Agent", "role": "agriculture-expert"}'
    )

    # Send welcome message to the room
    await ctx.room.local_participant.publish_data(
        "Namaste! Main KrishiMitra Agent bol raha hoon. Main aapke kisi bhi krishi sambandhi sawal ka jawab de sakta hoon. Aapke kiske bare mein jaanna chahte hain?",
        reliable=True,
    )

    # Listen for messages from participants
    @ctx.room.on("data_received")
    def on_data_received(data: rtc.DataPacket):
        asyncio.create_task(_handle_message(data))

    async def _handle_message(data: rtc.DataPacket):
        try:
            message = data.data.decode("utf-8")
            logger.info(f"Received message: {message}")
            
            # Simple response based on keywords
            response = _get_response(message)
            
            await ctx.room.local_participant.publish_data(
                response,
                reliable=True,
            )
        except Exception as e:
            logger.error(f"Error handling message: {e}")

    def _get_response(message: str) -> str:
        msg = message.lower()
        
        if any(word in msg for word in ["namaste", "hello", "hi", "कृषि"]):
            return "Namaste! Main KrishiMitra Agent hoon. Main aapke kisi bhi krishi sambandhi sawal ka jawab de sakta hoon."
        elif any(word in msg for word in ["soil", "मिट्टी", "नमी", "water", "पानी", "irrigation", "सिंचाई"]):
            return "Mitti ki nami ke baare mein jaanne ke liye, aap sensor dashboard check karein. Main aapko bata sakta hoon ki aapki mitti suki hai ya geeli."
        elif any(word in msg for word in ["weather", "मौसम", "temperature", "तापमान", "rain", "बारिश"]):
            return "Mausam ki jankari ke liye, aap home screen par weather check karein."
        elif any(word in msg for word in ["price", "कीमत", "market", "मंडी", "crop", "फसल"]):
            return "Fasal ki keematon ke liye, aap market prices screen check karein."
        elif any(word in msg for word in ["tips", "सलाह", "advice", "सुझाव"]):
            return "Krishi tips ke liye, aap farming tips screen check karein. Wahan aapko bahut suvidha milegi."
        else:
            return "Main samajh nahi paya. Aap dobara koshish karein ya main menu se koi vikalp chunein."

    logger.info("Agent is ready. Waiting for messages...")


if __name__ == "__main__":
    cli.run_app(
        cli.WorkerOptions(
            entrypoint_fnc=entrypoint,
        ),
    )

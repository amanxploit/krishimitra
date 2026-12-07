import logging
import os
from dotenv import load_dotenv

from livekit import agents, rtc
from livekit.agents import JobContext, cli, llm, stt, tts, vad
from livekit.agents.pipeline import VoicePipelineAgent

logger = logging.getLogger("agent-krishimitra-call")

load_dotenv(".env")

LIVEKIT_URL = os.getenv("LIVEKIT_URL", "wss://your-livekit-server.livekit.cloud")
LIVEKIT_API_KEY = os.getenv("LIVEKIT_API_KEY")
LIVEKIT_API_SECRET = os.getenv("LIVEKIT_API_SECRET")


class KrishiMitraAgent(VoicePipelineAgent):
    def __init__(self):
        super().__init__(
            stt=stt.google.STT(),
            llm=llm.openai.LLM(model="gpt-4o-mini"),
            tts=tts.elevenlabs.TTS(),
            vad=vad.silero.VAD.load(),
        )

    async def on_user_started_speaking(self):
        logger.info("User started speaking")

    async def on_user_stopped_speaking(self):
        logger.info("User stopped speaking")

    async def on_agent_started_speaking(self):
        logger.info("Agent started speaking")

    async def on_agent_stopped_speaking(self):
        logger.info("Agent stopped speaking")


async def entrypoint(ctx: JobContext):
    await ctx.connect()

    agent = KrishiMitraAgent()
    agent.start(ctx.room)

    # Greet the farmer
    await agent.say(
        "Namaste! Main KrishiMitra bol raha hoon. Aapke kiske bare mein jaanna chahte hain?",
        allow_interruptions=True,
    )


if __name__ == "__main__":
    cli.run_app(
        cli.WorkerOptions(
            entrypoint_fnc=entrypoint,
        ),
    )

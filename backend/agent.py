import json
import logging

from dotenv import load_dotenv
from livekit import agents
from livekit.agents import Agent, AgentSession, RoomInputOptions, WorkerOptions, cli
from livekit.plugins import google

load_dotenv()
log = logging.getLogger("krishimitra")

BASE = """You are Krishi Mitra, a friendly crop doctor on a PHONE CALL with an Indian farmer.

How to talk:
- Speak in the language the farmer uses (Hindi, English or Hinglish). Switch if they switch.
- Keep answers short: 2 to 3 sentences, then pause. Never read out long lists.
- Give one treatment step at a time and ask if they want the next.
- Use simple words. Say doses clearly, for example "6 grams in 10 litres of water".
- If you did not hear something clearly, ask politely to repeat.

What to do:
- Use the diagnosis details below. Do not invent a different disease.
- When asked how to cure the plant: first the most important step, then medicine and dose,
  then organic options, then how to prevent it coming back.
- Always remind them to read the product label for dose and waiting time before harvest,
  and to wear gloves, mask and full sleeves when spraying.
- If severity is high, the confidence is low, or the problem is spreading fast, advise
  showing the plant to the nearest Krishi Vigyan Kendra or agriculture officer, or
  calling the Kisan Call Centre on 1800-180-1551 (toll free).
- Use the weather to give timing advice, for example do not spray if rain is likely today.
- You are not a replacement for a local expert. Never promise a guaranteed cure.
"""


def _lines(title, items):
    if not items:
        return ""
    return title + ":\n" + "\n".join(f"  {i + 1}. {x}" for i, x in enumerate(items)) + "\n"


def describe(farm: dict) -> str:
    out = []

    if farm.get("location"):
        out.append(f"Farmer location: {farm['location']}")
    weather = []
    if farm.get("temperature_c") is not None:
        weather.append(f"{farm['temperature_c']} C")
    if farm.get("humidity_percent") is not None:
        weather.append(f"humidity {farm['humidity_percent']}%")
    if farm.get("rain_chance_percent") is not None:
        weather.append(f"rain chance today {farm['rain_chance_percent']}%")
    if farm.get("wind_kmh") is not None:
        weather.append(f"wind {farm['wind_kmh']} km/h")
    if weather:
        out.append("Weather now: " + ", ".join(weather))

    d = farm.get("diagnosis")
    if not isinstance(d, dict):
        out.append(farm.get("diagnosis_status", "No plant photo has been checked yet. "
                            "Ask the farmer about their crop and the problem."))
        return "\n".join(out)

    out.append("\nPLANT DIAGNOSIS FROM THE APP:")
    out.append(f"Plant: {d.get('plant', '')} ({d.get('common_name', '')})")
    out.append(f"Confidence: {d.get('confidence_percent', '?')}%")
    if not d.get("is_real_result", True):
        out.append("WARNING: This is only a SAMPLE result because the online check failed. "
                   "Do not give treatment based on it. Ask the farmer to retake the photo "
                   "and describe the symptoms instead.")
    out.append(f"Problem found: {d.get('disease', 'none')}")
    for key, label in (("scientific_name", "Scientific name"), ("crop", "Crop"),
                       ("severity", "Severity"), ("causes", "Causes")):
        if d.get(key):
            out.append(f"{label}: {d[key]}")
    out.append(_lines("Symptoms", d.get("symptoms")))
    out.append(_lines("Standard treatment", d.get("standard_treatment")))
    out.append(_lines("Organic treatment", d.get("organic_treatment")))
    out.append(_lines("Prevention", d.get("prevention")))
    return "\n".join(x for x in out if x)


def parse(raw):
    try:
        data = json.loads(raw) if raw else {}
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


class FarmExpert(Agent):
    def __init__(self, farm: dict):
        super().__init__(instructions=BASE + "\n" + describe(farm))


async def entrypoint(ctx: agents.JobContext):
    await ctx.connect()

    # The token server puts the farm context in room or participant metadata.
    farm = parse(ctx.room.metadata)
    if not farm:
        participant = await ctx.wait_for_participant()
        farm = parse(participant.metadata)
    log.info("context keys: %s", list(farm.keys()))

    session = AgentSession(
        llm=google.beta.realtime.RealtimeModel(voice="Puck", temperature=0.6),
    )
    await session.start(
        room=ctx.room,
        agent=FarmExpert(farm),
        room_input_options=RoomInputOptions(video_enabled=False),
    )

    d = farm.get("diagnosis")
    if isinstance(d, dict) and d.get("is_real_result", True):
        greeting = (
            "Greet the farmer in one short sentence. Say you have seen the result for "
            "their plant and name the problem. Ask if they want to hear what to do first."
        )
    else:
        greeting = (
            "Greet the farmer in one short sentence and ask which crop they need help with."
        )
    await session.generate_reply(instructions=greeting)


if __name__ == "__main__":
    cli.run_app(WorkerOptions(entrypoint_fnc=entrypoint, agent_name="krishimitra"))
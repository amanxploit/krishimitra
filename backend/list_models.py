import os, json, urllib.request
from dotenv import load_dotenv

load_dotenv(".env")
key = os.getenv("GOOGLE_API_KEY")
print("Key loaded:", bool(key))

url = f"https://generativelanguage.googleapis.com/v1beta/models?pageSize=200&key={key}"
try:
    data = json.load(urllib.request.urlopen(url))
    for m in data.get("models", []):
        if "bidiGenerateContent" in m.get("supportedGenerationMethods", []):
            print(m["name"])
except Exception as e:
    print("ERROR:", e)
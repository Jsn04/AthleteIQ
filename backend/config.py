import os
from dotenv import load_dotenv 

load_dotenv()  

# ── Swap model here in one line ───────────────────────────────────────────────
AI_PROVIDER = "groq"
AI_MODEL    = "openai/gpt-oss-20b"   # on Groq; compound-mini was decommissioned Sep 2026
ASSISTANT_MODEL = "openai/gpt-oss-120b"  # Pacer's chat; falls back to AI_MODEL
# ─────────────────────────────────────────────────────────────────────────────

GROQ_API_KEY      = os.getenv("GROQ_API_KEY", "")
OPENAI_API_KEY    = os.getenv("OPENAI_API_KEY", "")
ANTHROPIC_API_KEY = os.getenv("ANTHROPIC_API_KEY", "")
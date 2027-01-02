import logging
import traceback

from fastapi import Depends, FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from dotenv import load_dotenv
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware

load_dotenv()

from access import guard
from limiter import limiter
from routes import athletes, wellness, ai, auth, session_planner, injuries, attendance, reports, payments, vitals, messages, devices, assistant, performance

# Every route is behind `guard`, which looks up who may use it in access.py.
app = FastAPI(dependencies=[Depends(guard)], docs_url=None, redoc_url=None, openapi_url=None)

app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)
app.add_middleware(SlowAPIMiddleware)

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:3000",
        "https://athlete-iq-git-main-jineshnanal04-gmailcoms-projects.vercel.app",
        "https://athlete-iq-dun.vercel.app",
        "https://athleteiqhq.com",
        "https://www.athleteiqhq.com",
    ],
    allow_origin_regex=r"https://athlete-iq.*\.vercel\.app",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
    # The browser asks once a day instead of before every request.
    max_age=86400,
)


@app.exception_handler(Exception)
async def unhandled_exception_handler(request: Request, exc: Exception):
    # Runs inside the middleware stack, so CORSMiddleware attaches headers
    # to the error response instead of stripping them (Starlette gotcha).
    logging.error("Unhandled error on %s: %s\n%s", request.url.path, exc, traceback.format_exc())
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error", "path": request.url.path},
    )

app.include_router(athletes.router, prefix="/athletes")
app.include_router(wellness.router, prefix="/wellness")
app.include_router(ai.router, prefix="/ai")
app.include_router(auth.router, prefix="/auth")
app.include_router(session_planner.router, prefix="/session-planner") 
app.include_router(injuries.router, prefix="/injuries") 
app.include_router(attendance.router, prefix="/attendance")
app.include_router(reports.router, prefix="/reports")
app.include_router(payments.router, prefix="/payments")
app.include_router(vitals.router, prefix="/vitals")
app.include_router(devices.router, prefix="/devices")
app.include_router(messages.router, prefix="/messages")
app.include_router(assistant.router, prefix="/assistant")
app.include_router(performance.router, prefix="/performance")

@app.api_route("/health", methods=["GET", "HEAD"])
async def health():
    # HEAD support is required so uptime monitors (UptimeRobot, etc.)
    # that default to HEAD requests don't get a 405 and flag the
    # service as down.
    return {"status": "ok"}

@app.get("/")
def root():
    return {"status": "AthleteIQ backend running"}
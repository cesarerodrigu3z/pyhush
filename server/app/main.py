from fastapi import FastAPI

app = FastAPI(
    title="PyHush",
    description=(
        "A secrets management service. Store and retrieve versioned secrets "
        "securely; discover them through the metadata-only Hush Assistant."
    ),
    version="0.1.0",
)


@app.get("/")
async def root():
    return {"message": "Hello PyHush!"}


@app.get("/health", tags=["observability"])
async def health():
    return {"status": "ok"}

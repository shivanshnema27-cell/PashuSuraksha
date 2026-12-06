"""PashuSuraksha API entry point. Shivansh builds the routers listed in docs/team/README_Shivansh.md."""
from fastapi import FastAPI

app = FastAPI(title="PashuSuraksha API", version="0.1.0")


@app.get("/health")
def health() -> dict:
    return {"ok": True}

"""OWNED BY OM. Stub so the backend runs; replace with the real implementation (docs/team/README_Om.md, O4)."""
from uuid import UUID


def refresh_weather(village_ids: list[UUID] | None = None) -> int:
    return 0


def get_weather_score(village_id: UUID) -> int:
    """0..30 (contract C5)."""
    return 0

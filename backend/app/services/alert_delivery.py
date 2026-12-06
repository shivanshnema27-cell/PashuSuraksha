"""OWNED BY OM. Stub so the backend runs; replace with the real implementation (docs/team/README_Om.md, O5)."""
from uuid import UUID


def deliver_alert(alert_id: UUID) -> dict:
    print(f"[alert_delivery stub] alert {alert_id}")
    return {"queued": 0, "sent": 0, "failed": 0}

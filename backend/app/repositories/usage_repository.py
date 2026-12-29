from typing import Any, Dict, List

from backend.app.models.usage_event import UsageEvent
from backend.app.repositories.base import BaseRepository
from sqlalchemy import func, select
from sqlalchemy.orm import Session


class UsageEventRepository(BaseRepository[UsageEvent]):
    def __init__(self, db: Session):
        super().__init__(UsageEvent, db)

    def log_event(
        self,
        user_id: str,
        event_type: str,
        tokens_used: int = 0,
        cost_usd: float = 0.0,
        latency_ms: int = 0,
        model_name: str = "",
    ) -> UsageEvent:
        event = UsageEvent(
            user_id=user_id,
            event_type=event_type,
            tokens_used=tokens_used,
            cost_usd=cost_usd,
            latency_ms=latency_ms,
            model_name=model_name,
        )
        return self.create(event)

    def list_by_user(self, user_id: str, limit: int = 50, offset: int = 0) -> List[UsageEvent]:
        stmt = (
            select(UsageEvent)
            .where(UsageEvent.user_id == user_id)
            .order_by(UsageEvent.created_at.desc())
            .limit(limit)
            .offset(offset)
        )
        return list(self.db.scalars(stmt).all())

    def get_user_summary(self, user_id: str) -> Dict[str, Any]:
        stmt = (
            select(
                func.count(UsageEvent.id).label("total_events"),
                func.coalesce(func.sum(UsageEvent.tokens_used), 0).label("total_tokens"),
                func.coalesce(func.sum(UsageEvent.cost_usd), 0.0).label("total_cost_usd"),
            )
            .where(UsageEvent.user_id == user_id)
        )
        row = self.db.execute(stmt).one()
        return {
            "total_events": row.total_events,
            "total_tokens": row.total_tokens,
            "total_cost_usd": float(row.total_cost_usd),
        }

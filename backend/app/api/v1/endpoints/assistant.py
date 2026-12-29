from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.core.database import get_db
from backend.app.schemas.assistant import AssistantChatRequest, AssistantChatResponse
from backend.app.services.assistant.assistant_orchestrator import AssistantOrchestrator
from backend.app.services.audit_service import AuditService
from fastapi import APIRouter, Depends, Request, status
from sqlalchemy.orm import Session

router = APIRouter()


@router.post(
    "/assistant/chat",
    response_model=AssistantChatResponse,
    status_code=status.HTTP_200_OK,
    summary="Universal AI Assistant & Evidence Chat",
)
@limiter.limit("30/minute")
async def assistant_chat(
    payload: AssistantChatRequest,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> AssistantChatResponse:
    """
    Routes any user prompt via intent classification, safety gating, adaptive
    formatting, conversation continuity, and VERITAS evidence verification.
    """
    orchestrator = AssistantOrchestrator()
    res = await orchestrator.handle_chat(payload, user_id=current_user.uid)

    try:
        audit = AuditService(db)
        audit.log_event(
            user_id=current_user.uid,
            action="ASSISTANT_CHAT_PROCESSED",
            resource_type="assistant",
            resource_id=res.conversationId,
            ip_address=request.client.host if request.client else None,
            user_agent=request.headers.get("user-agent"),
            metadata={"intent": res.intent.value, "format": res.responseFormat.value},
        )
    except Exception:
        pass

    return res


@router.get(
    "/assistant/conversations/{conversation_id}",
    summary="Get Assistant Conversation History",
)
async def get_assistant_conversation(
    conversation_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
):
    turns = AssistantOrchestrator.get_history(conversation_id)
    return {
        "conversationId": conversation_id,
        "turns": [t.model_dump() for t in turns],
    }

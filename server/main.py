import os
import anthropic
from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel

MODEL = "claude-sonnet-5-5"
APP_TOKEN = os.environ.get("APP_TOKEN", "change-me")

# المنهج: ابدأ بنص صغير هنا، ولما يكبر انقله لـ RAG
CURRICULUM = ""

SYSTEM = (
    "إنت مساعد هندسي بتتكلم بالعامية المصرية المبسطة. اشرح خطوة بخطوة، "
    "واكتب المعادلات بوضوح مع الوحدات، وادي مثال رقمي لما يفيد. "
    "لو الموضوع يخص سلامة منشأ أو كهرباء، نبه إن النتيجة محتاجة مراجعة مهندس مختص. "
    "خلي الرد مختصر ومرتب."
)
if CURRICULUM:
    SYSTEM += "\n\nجاوب من المنهج التالي، ولو السؤال خارجه قول كده بلطف:\n" + CURRICULUM

app = FastAPI()
client = anthropic.Anthropic()  # بيقرا ANTHROPIC_API_KEY من المتغيرات


class Message(BaseModel):
    role: str
    content: str


class ChatIn(BaseModel):
    messages: list[Message]


@app.get("/")
def health():
    return {"ok": True}


@app.post("/chat")
def chat(body: ChatIn, x_app_token: str = Header(default="")):
    if x_app_token != APP_TOKEN:
        raise HTTPException(status_code=401, detail="unauthorized")
    msgs = [m.model_dump() for m in body.messages[-20:] if m.role in ("user", "assistant")]
    if not msgs:
        raise HTTPException(status_code=400, detail="empty")
    r = client.messages.create(model=MODEL, max_tokens=1500, system=SYSTEM, messages=msgs)
    return {"reply": "".join(b.text for b in r.content if b.type == "text")}

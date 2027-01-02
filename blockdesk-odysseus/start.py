"""Runs under the upstream non-root entrypoint after setup creates the database."""
import json
import os
from pathlib import Path
import sys

sys.path.insert(0, "/app")
from core.database import ModelEndpoint, SessionLocal

marker = Path("/app/data/.blockdesk-ajax-configured")
url = "http://ajax:8080/v1"
model = "Ajax-9B"
if not marker.exists():
    with SessionLocal() as db:
        if not db.query(ModelEndpoint).filter_by(base_url=url).first():
            db.add(ModelEndpoint(
                id="local-blockdesk-ajax", name="Ajax 9B", base_url=url,
                is_enabled=True, model_type="llm", endpoint_kind="local",
                model_refresh_mode="manual", supports_tools=True,
                cached_models=json.dumps([model]), pinned_models=json.dumps([model]),
                model_tool_modes=json.dumps({model: "spec"}),
            ))
            db.commit()
            print("Registered Ajax-9B in Odysseus", flush=True)
    marker.touch()

os.environ.pop("ODYSSEUS_ADMIN_PASSWORD", None)
os.execv(sys.executable, [sys.executable, "-m", "uvicorn", "app:app", "--host", "0.0.0.0", "--port", "7000", "--no-access-log"])

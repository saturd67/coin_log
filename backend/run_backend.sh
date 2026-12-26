#!/bin/bash
source .venv-linux/bin/activate
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile /etc/ssl/myapp/server.key --ssl-certfile /etc/ssl/myapp/server.crt
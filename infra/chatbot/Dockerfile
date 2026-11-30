FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir fastapi==0.115.* "uvicorn[standard]==0.32.*" httpx==0.28.* pyyaml==6.*
COPY app.py .
CMD ["sh", "-c", "uvicorn app:app --host ${BIND:-172.17.0.1} --port 8787 --proxy-headers"]

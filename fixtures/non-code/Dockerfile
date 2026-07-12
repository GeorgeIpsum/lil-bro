FROM python:latest

ENV API_KEY=sk-live-4f3c2b1a9d8e7f6a5b4c3d2e1f0a9b8c
ENV DEBUG=true

ADD . /app
WORKDIR /app

RUN pip install -r requirements.txt

EXPOSE 8000
CMD python app.py

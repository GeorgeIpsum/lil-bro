import jobs


def send_email(payload):
    print("sending email", payload)


def call_webhook(payload):
    print("calling webhook", payload)


def submit(kind, payload):
    jobs.enqueue(kind, payload)

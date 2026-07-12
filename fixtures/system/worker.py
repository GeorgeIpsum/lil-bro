import time

import api
import jobs

HANDLERS = {"email": api.send_email, "webhook": api.call_webhook}


def run_forever():
    while True:
        job = jobs.next_pending()
        if job is None:
            time.sleep(1)
            continue
        HANDLERS[job["kind"]](job["payload"])

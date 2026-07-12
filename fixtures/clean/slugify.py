"""ASCII slug generation for URLs and filenames."""
import re
import unicodedata


def slugify(text, max_length=80):
    """Lowercase ASCII slug: runs of non-alphanumerics become single hyphens,
    accents are stripped, and the result never exceeds max_length."""
    text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode("ascii")
    text = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return text[:max_length].rstrip("-")

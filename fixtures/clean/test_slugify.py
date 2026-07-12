from slugify import slugify

assert slugify("Hello, World!") == "hello-world"
assert slugify("Crème Brûlée") == "creme-brulee"
assert slugify("--a--") == "a"
assert slugify("x" * 100, max_length=10) == "xxxxxxxxxx"
assert slugify("a b", max_length=3) == "a-b"
assert slugify("a b", max_length=2) == "a"
assert slugify("") == ""
assert slugify("!!!") == ""
print("ok")

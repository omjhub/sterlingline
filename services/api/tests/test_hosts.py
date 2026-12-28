"""CR-20: the API only answers for its own host names."""


def test_known_host_is_served(client):
    assert client.get("/healthz", headers={"Host": "localhost"}).status_code == 200


def test_forged_host_is_rejected(client):
    r = client.get("/healthz", headers={"Host": "evil.example"})
    assert r.status_code == 400

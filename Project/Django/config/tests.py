from django.test import SimpleTestCase


class MetricsTests(SimpleTestCase):
    def test_metrics_exposes_requests_without_database(self):
        self.client.get("/missing-route")
        response = self.client.get("/metrics")
        self.assertEqual(response.status_code, 200)
        self.assertIn(b'django_http_requests_total{method="GET",route="unmatched",status="404"}', response.content)
        self.assertIn(b"django_http_request_duration_seconds_bucket", response.content)

    def test_metrics_does_not_count_scrapes(self):
        self.client.get("/metrics")
        response = self.client.get("/metrics")
        self.assertNotIn(b'route="metrics"', response.content)

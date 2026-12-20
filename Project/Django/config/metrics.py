"""Per-pod metrics; the chart runs one Gunicorn worker per pod."""
from time import perf_counter

from django.http import HttpResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

REQUESTS = Counter("django_http_requests_total", "Completed HTTP requests", ["method", "route", "status"])
DURATION = Histogram("django_http_request_duration_seconds", "HTTP request duration", ["method", "route"])


def metrics_view(request):
    return HttpResponse(generate_latest(), content_type=CONTENT_TYPE_LATEST)


class MetricsMiddleware:
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        start = perf_counter()
        response = self.get_response(request)
        if request.path != "/metrics":
            match = request.resolver_match
            route = match.route if match else "unmatched"
            REQUESTS.labels(request.method, route, str(response.status_code)).inc()
            DURATION.labels(request.method, route).observe(perf_counter() - start)
        return response

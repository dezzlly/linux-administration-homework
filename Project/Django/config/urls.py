from config.metrics import metrics_view
from django.contrib import admin
from django.urls import path

from notes.views import health, home

urlpatterns = [
    path("metrics", metrics_view),
    path("", home, name="home"),
    path("health/", health, name="health"),
    path("admin/", admin.site.urls),
]

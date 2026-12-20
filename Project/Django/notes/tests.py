from unittest.mock import patch

from django.db import OperationalError
from django.test import Client, TestCase
from django.urls import reverse

from .models import Note


class NotesTests(TestCase):
    def test_note_is_saved_and_displayed(self):
        response = self.client.post(reverse("home"), {"text": "Перевірка PostgreSQL"})
        self.assertRedirects(response, reverse("home"))
        self.assertEqual(Note.objects.get().text, "Перевірка PostgreSQL")
        self.assertContains(self.client.get(reverse("home")), "Перевірка PostgreSQL")

    def test_blank_and_long_notes_are_rejected(self):
        for text in ("   ", "x" * 201):
            with self.subTest(text=text):
                response = self.client.post(reverse("home"), {"text": text})
                self.assertEqual(response.status_code, 200)
                self.assertTrue(response.context["form"].errors)
        self.assertFalse(Note.objects.exists())

    def test_note_html_is_escaped(self):
        Note.objects.create(text="<script>alert(1)</script>")
        response = self.client.get(reverse("home"))
        self.assertContains(response, "&lt;script&gt;alert(1)&lt;/script&gt;")
        self.assertNotContains(response, "<script>")

    def test_post_requires_csrf_token(self):
        response = Client(enforce_csrf_checks=True).post(reverse("home"), {"text": "test"})
        self.assertEqual(response.status_code, 403)
        self.assertFalse(Note.objects.exists())

    def test_health_checks_postgresql(self):
        self.assertEqual(self.client.get(reverse("health")).json(), {"status": "ok", "database": "postgresql"})

    def test_health_returns_503_when_database_is_unavailable(self):
        with patch("notes.views.connection.cursor", side_effect=OperationalError("offline")):
            response = self.client.get(reverse("health"))
        self.assertEqual(response.status_code, 503)
        self.assertEqual(response.json()["database"], "unavailable")

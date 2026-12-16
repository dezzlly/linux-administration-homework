from django.db import models


class Note(models.Model):
    text = models.CharField("Нотатка", max_length=200)
    created_at = models.DateTimeField("Створено", auto_now_add=True)

    class Meta:
        ordering = ["-created_at", "-pk"]

    def __str__(self):
        return self.text

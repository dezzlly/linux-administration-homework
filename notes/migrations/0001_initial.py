from django.db import migrations, models


class Migration(migrations.Migration):
    initial = True
    dependencies = []
    operations = [
        migrations.CreateModel(
            name="Note",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("text", models.CharField(max_length=200, verbose_name="Нотатка")),
                ("created_at", models.DateTimeField(auto_now_add=True, verbose_name="Створено")),
            ],
            options={"ordering": ["-created_at", "-pk"]},
        ),
    ]

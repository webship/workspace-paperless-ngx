"""A user of the project's Paperless-ngx made (or set again), or removed, inside the app's own Django shell. The
Paperless-ngx builder of the Webship Workspace copies this file into the project (.webship-paperless/) and runs

    python3 manage.py shell -c "exec(open('<this file>').read())"

in the app's container, with three lines on the standard input: the user's name, its role (admin, viewer or remove)
and its password (none for remove). The password is never on a command line or in the environment.

  admin    a superuser
  viewer   may view the documents, their tags, correspondents, document types, storage paths and saved views, and its
           own UI settings; may change nothing else
  remove   the user is removed

It says "made <name>" or "removed <name>", which the builder waits for.
"""
import sys

from django.contrib.auth.models import Permission
from django.contrib.auth.models import User

name = sys.stdin.readline().strip()
role = sys.stdin.readline().strip()
password = sys.stdin.readline().strip()

if not name or role not in ('admin', 'viewer', 'remove'):
    raise SystemExit('A name and a role (admin, viewer or remove), please.')

if role == 'remove':
    User.objects.filter(username=name).delete()
    print(f'removed {name}')
else:
    if len(password) < 12:
        raise SystemExit('The password must be 12 characters or more.')
    user, _ = User.objects.get_or_create(username=name)
    user.is_staff = role == 'admin'
    user.is_superuser = role == 'admin'
    user.is_active = True
    user.set_password(password)
    user.save()
    if role == 'viewer':
        codenames = ['view_document', 'view_tag', 'view_correspondent', 'view_documenttype', 'view_storagepath',
                     'view_savedview', 'view_note', 'view_uisettings', 'change_uisettings', 'add_uisettings']
        user.user_permissions.set(Permission.objects.filter(content_type__app_label='documents', codename__in=codenames))
    print(f'made {name}')

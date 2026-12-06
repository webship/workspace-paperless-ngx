"""The settings of a project's Paperless-ngx when its address is https, written by the Paperless-ngx builder of the
Webship Workspace: the app's own settings, with its session and CSRF cookies flagged Secure.

Paperless-ngx reads no setting of its environment for that (its settings take PAPERLESS_PROXY_SSL_HEADER and
PAPERLESS_USE_X_FORWARD_HOST, not Django's SESSION_COOKIE_SECURE or CSRF_COOKIE_SECURE), so behind a TLS proxy
(DDEV's router) its cookies would go out without Secure. The builder points DJANGO_SETTINGS_MODULE here, for an https
address only: a Secure cookie never comes back over plain http.
"""
import paperless.settings as _app

# Every setting of the app, as it reads them: Django takes each upper-case name, its private ones (_CHANNELS_REDIS_URL)
# too, which `import *` would leave out.
globals().update({name: value for name, value in vars(_app).items() if name.isupper()})

SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True

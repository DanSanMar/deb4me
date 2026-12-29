#!/bin/sh
# Sesión X de Deb4me (fallback para startx / xsession):
# delega en deb4me-session, que aplica el perfil y abre la configuración inicial.
exec /usr/local/bin/deb4me-session

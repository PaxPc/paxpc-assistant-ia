# Environnement uv confiné au projet (Python, cache, outils)
R=@DEST@
export UV=$R/outils/venv-uv/bin/uv UV_PYTHON_INSTALL_DIR=$R/outils/python UV_CACHE_DIR=$R/outils/cache-uv UV_PYTHON_PREFERENCE=only-managed

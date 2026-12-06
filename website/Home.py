"""Website entry point. Om builds the pages listed in docs/team/README_Om.md (O2, O3)."""
import os

import requests
import streamlit as st

st.set_page_config(page_title="PashuSuraksha", layout="wide")
st.title("PashuSuraksha")
st.caption("Livestock disease early-warning system")

api = st.secrets.get("API_BASE_URL", os.getenv("API_BASE_URL", "http://localhost:8000"))
try:
    ok = requests.get(f"{api}/health", timeout=3).json().get("ok")
    st.success(f"API reachable at {api}" if ok else "API responded, but not healthy")
except Exception:
    st.warning(f"API not reachable at {api}")
st.info("Login, dashboard, risk map and the other pages are built per docs/team/README_Om.md.")

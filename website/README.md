# website/  (owner: Om)
Streamlit website (web portal) for officials, vets and lab staff. Full spec: `../docs/team/README_Om.md`.

```bash
cd website
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .streamlit/secrets.toml.example .streamlit/secrets.toml
streamlit run Home.py
```
Also owns two backend files: `backend/app/services/alert_delivery.py` and `weather.py`.

.PHONY: backend-install backend-run backend-test website-install website-run
backend-install:
	cd backend && pip install -r requirements.txt
backend-run:
	cd backend && uvicorn app.main:app --reload
backend-test:
	cd backend && pytest -q
website-install:
	cd website && pip install -r requirements.txt
website-run:
	cd website && streamlit run Home.py

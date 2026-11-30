@echo off
echo Iniciando Backend (Java) y Frontend (Vue)...

start "Backend Java" cmd /k "cd backend-java && mvnw.cmd spring-boot:run"
start "Frontend Vue" cmd /k "cd frontend-vue && npm run dev"
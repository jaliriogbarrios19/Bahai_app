@echo off
set FLUTTER=C:\Users\Usuario\flutter_3.41.9\flutter\bin\flutter.bat
set SUPABASE_URL=https://qrgmenhotthdrqcpsrfv.supabase.co
set SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFyZ21lbmhvdHRoZHJxY3BzcmZ2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg2MDA5NDYsImV4cCI6MjA5NDE3Njk0Nn0.00mYDOiGj9tFTd-xpelFrVcojrQjMaM1-6hqs6A6ha0

echo Starting Bahai App...
%FLUTTER% run -d windows --dart-define=SUPABASE_URL=%SUPABASE_URL% --dart-define=SUPABASE_ANON_KEY=%SUPABASE_ANON_KEY%
pause

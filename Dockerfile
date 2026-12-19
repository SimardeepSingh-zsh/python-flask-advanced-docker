# Stage 1: Base Image (Python 3.9 is end of life; slim keeps the image small)
FROM python:3.12-slim AS base

# Set environment variables
# (PIP_NO_CACHE_DIR=off confusingly *disables* the cache in pip; use 1)
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Install dependencies
RUN pip install --upgrade pip

# Stage 2: Build Dependencies
FROM base AS build-dependencies

# Create and set the working directory
WORKDIR /build

# Copy only the requirements file initially to leverage caching
COPY requirements.txt .

# Install dependencies with caching
RUN pip install --prefix="/install" -r requirements.txt

# Stage 3: Application Build
FROM base AS application-build

# Set the working directory inside the container
WORKDIR /app

# Copy only necessary files from the build-dependencies stage
COPY --from=build-dependencies /install /usr/local

# Copy the rest of the application code
COPY . .

# Perform additional build steps if needed
# For example, if you have a frontend build process

# Stage 4: Production
FROM base AS production

# Set the working directory inside the container
WORKDIR /app

# Copy the installed packages *and* the application code. The previous
# version only copied /usr/local, so the final image had no app.py and
# 'flask run' could not find the application.
COPY --from=application-build /usr/local /usr/local
COPY --from=application-build /app /app

# Run as an unprivileged user (numeric UID so Kubernetes can verify it)
RUN useradd --system --uid 10001 --no-create-home appuser
USER 10001

# Set environment variables (FLASK_ENV was removed in Flask 2.3)
ENV FLASK_APP=app.py \
    FLASK_RUN_HOST=0.0.0.0 \
    FLASK_RUN_PORT=5000

# Expose the application port
EXPOSE 5000

# Command to run the application.
# 'flask run' is Flask's development server. For production, add gunicorn to
# requirements.txt and use instead:
#   CMD ["gunicorn", "--bind", "0.0.0.0:5000", "app:app"]
CMD ["flask", "run"]

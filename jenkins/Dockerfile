# Jenkins that can start Docker containers, so pipelines can use
# `agent { docker { ... } }` (the Flutter build runs in a Flutter image).
#
# Build and run (your jobs and settings stay in the jenkins_home volume):
#   docker build -t expense-jenkins jenkins/
#   docker rm -f jenkins
#   docker run -d --name jenkins --restart unless-stopped \
#     -p 8080:8080 -p 50000:50000 \
#     -v jenkins_home:/var/jenkins_home \
#     -v /var/run/docker.sock:/var/run/docker.sock --group-add 0 \
#     expense-jenkins
FROM jenkins/jenkins:lts

USER root
# Only the Docker CLI: it talks to Docker Desktop through the mounted socket
COPY --from=docker:27-cli /usr/local/bin/docker /usr/local/bin/docker
USER jenkins

# Docker Pipeline plugin: provides `agent { docker { ... } }`
RUN jenkins-plugin-cli --plugins docker-workflow

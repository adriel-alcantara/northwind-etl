# Jenkins com o Apache Hop e o dbt, para orquestrar o pipeline completo dentro do Docker.
# Contexto do build: a raiz do repositório (ver o serviço jenkins no docker-compose.yml).
FROM jenkins/jenkins:lts-jdk21

USER root

# Python para o dbt, unzip para instalar o Hop
# e tzdata para os horários dos logs no fuso configurado no compose
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 python3-venv unzip tzdata \
    && rm -rf /var/lib/apt/lists/*

# Apache Hop na mesma versão do desenvolvimento, com o checksum oficial conferido.
# O zip vem do espelho da Apache, mais rápido, ou do arquivo histórico, quando a versão já saiu do espelho.
ARG HOP_VERSION=2.20.0
ARG HOP_FILE=apache-hop-client-${HOP_VERSION}.zip
RUN { curl -fsSL -o /tmp/hop.zip "https://dlcdn.apache.org/hop/${HOP_VERSION}/${HOP_FILE}" \
      || curl -fsSL -o /tmp/hop.zip "https://archive.apache.org/dist/hop/${HOP_VERSION}/${HOP_FILE}"; } \
    && curl -fsSL -o /tmp/hop.zip.sha512 "https://archive.apache.org/dist/hop/${HOP_VERSION}/${HOP_FILE}.sha512" \
    && echo "$(cut -d ' ' -f 1 /tmp/hop.zip.sha512)  /tmp/hop.zip" | sha512sum -c - \
    && unzip -q /tmp/hop.zip -d /opt \
    && rm /tmp/hop.zip /tmp/hop.zip.sha512 \
    && chmod +x /opt/hop/*.sh \
    && chown -R jenkins:jenkins /opt/hop

# dbt num ambiente virtual, nas versões fixadas no projeto
COPY dbt/requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/dbt \
    && /opt/dbt/bin/pip install --no-cache-dir -r /tmp/requirements.txt \
    && rm /tmp/requirements.txt

# O repositório é montado no contêiner com outro dono; o git precisa confiar nele para clonar
RUN git config --system --add safe.directory '*'

USER jenkins

# Plugins: configuração como código, pipeline, visualização das etapas, horário no log e calendário das execuções
COPY docker/jenkins/plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

# Configuração do Jenkins (usuário, permissões, visões e o job) e o Jenkinsfile do job, aplicados a cada inicialização
COPY docker/jenkins/casc.yaml /usr/share/jenkins/casc.yaml
COPY Jenkinsfile /usr/share/jenkins/Jenkinsfile

ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/casc.yaml \
    JAVA_OPTS="-Djenkins.install.runSetupWizard=false" \
    HOP_HOME=/opt/hop \
    PATH="/opt/dbt/bin:${PATH}"

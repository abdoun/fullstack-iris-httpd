FROM containers.intersystems.com/intersystems/iris-community:2026.3

#RUN iris start IRIS
USER root
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano

COPY ./cls/ /opt/iris-cls/
COPY ./scripts/ /scripts/
RUN chmod +x /scripts/init.sh \
    && chown -R ${ISC_PACKAGE_MGRUSER}:${ISC_PACKAGE_MGRGROUP} /opt/iris-cls /scripts

USER ${ISC_PACKAGE_MGRUSER}

FROM containers.intersystems.com/intersystems/iris-community:2020.3.0.221.0
FROM httpd

COPY ./conf/httpd.conf /usr/local/apache2/conf/httpd.conf

COPY --from=0 ./usr/irissys/csp/bin /opt/cspgateway/bin/
COPY ./csp/CSP.ini /opt/cspgateway/bin/CSP.ini
COPY ./csp/CSP.log /opt/cspgateway/bin/CSP.log

#RUN chmod -R 777 /opt/cspgateway


#Here is where you'd copy your application files in
COPY ./html/ /usr/local/apache2/htdocs/

USER root
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano
#USER daemon
USER ${ISC_PACKAGE_MGRUSER}

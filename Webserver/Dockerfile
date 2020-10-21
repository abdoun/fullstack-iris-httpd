FROM containers.intersystems.com/intersystems/iris-community:2020.3.0.221.0
#FROM containers.intersystems.com/intersystems/webgateway:2020.3.0.221.0
#FROM containers.intersystems.com/intersystems/webgateway:2020.2.0.211.0

FROM httpd

COPY ./conf/httpd.conf /usr/local/apache2/conf/httpd.conf

COPY --from=0 ./usr/irissys/csp/bin /opt/cspgateway/bin/
COPY ./csp/CSP.ini /opt/cspgateway/bin/CSP.ini
COPY ./csp/CSP.log /opt/cspgateway/bin/CSP.log


#Here is where you'd copy your application files in
COPY ./html/ /usr/local/apache2/htdocs/

USER root


COPY ./ssl/ /usr/local/apache2/conf/ssl_cert/

COPY ./conf/httpd-ssl.conf /usr/local/apache2/conf/extra/httpd-ssl.conf


RUN chmod +x /usr/local/apache2/conf/ssl_cert/passphrase.sh
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano

USER ${ISC_PACKAGE_MGRUSER}
WORKDIR /opt/cspgateway/bin/
RUN chown ${ISC_PACKAGE_MGRUSER}:${ISC_PACKAGE_IRISGROUP} /opt/cspgateway/bin/CSP.ini

RUN chmod go+w /opt/cspgateway/bin/CSP.ini


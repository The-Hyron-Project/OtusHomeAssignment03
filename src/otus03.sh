#!/bin/bash
#Устанавливаем и запускам миникуб
ansible-playbook -i ./ansible/hosts.ini ./ansible/playbook.yml

#Развёртывание образов с тестами
git clone https://github.com/The-Hyron-Project/OtusHomeAssignment01.git
cd OtusHomeAssignment01
docker build -t localhost:5000/ui-tests  .
cd ..


git clone https://github.com/The-Hyron-Project/OtusHomeAssignment02.git
cd OtusHomeAssignment02/
docker build -t localhost:5000/api-tests .
cd ..


#Манифест по разворачиванию регистра в minikub
cat << 'EOF' > registry.yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: registry-pvc
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: docker-registry
spec:
  replicas: 1
  selector:
    matchLabels:
      app: docker-registry
  template:
    metadata:
      labels:
        app: docker-registry
    spec:
      containers:
        - name: registry
          image: registry:2
          ports:
            - containerPort: 5000
          resources:
            requests:
              memory: "128Mi"
              cpu: "100m"
            limits:
              memory: "512Mi"
              cpu: "500m"
          volumeMounts:
            - name: registry-data
              mountPath: /var/lib/registry
      volumes:
        - name: registry-data
          persistentVolumeClaim:
            claimName: registry-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: registry-service
spec:
  type: NodePort
  selector:
    app: docker-registry
  ports:
    - port: 5000
      targetPort: 5000
      nodePort: 30500
EOF

#разворачиваем регистр и запускаем портфорвард
kubectl apply -f registry.yaml 
kubectl wait --for=condition=Ready pod -l app=docker-registry --timeout=120s
until kubectl get svc registry-service -o jsonpath='{.spec.clusterIP}' 2>/dev/null; do
    sleep 2
done
kubectl port-forward svc/registry-service 5000:5000 &
until curl localhost:5000 2>/dev/null; do
    sleep 2
done

#Пушим образы
docker push localhost:5000/ui-tests
docker push localhost:5000/api-tests

#Отображаем запушенные образы
curl http://localhost:5000/v2/_catalog

#Получаем адрес регистра
REG_IP=$(kubectl get svc registry-service -o jsonpath='{.spec.clusterIP}')

#указываем адрес регистра, чтобы миникуб понимал откуда брать образы
minikube ssh "echo '$REG_IP registry' | sudo tee -a /etc/hosts"

#Запускаем под ui тестов
#kubectl apply -f OtusHomeAssignment01/devops/ui.tests.deployment.yaml
kubectl apply -f ./devops/ui.tests.deployment.yaml

#Создаём папку для отчётов
mkdir reports

#Ждём заверения ui тестов и в случае успеха скачиваем отчёт и отображаем результаты
if kubectl wait --for=condition=complete job/ui-tests --timeout=900s; then
    cp -r /allure_report/ui_tests ./reports
    echo 
    echo "Результат выполнения UI тестов"
    cat ./reports/ui_tests/widgets/summary.json
    echo
fi

#Запускаем под api тестов
#kubectl apply -f OtusHomeAssignment02/devops/api.tests.deployment.yaml
kubectl apply -f ./devops/api.tests.deployment.yaml

#Ждём заверения api тестов и в случае успеха скачиваем отчёт и отображаем результаты
if kubectl wait --for=condition=complete job/api-tests --timeout=900s; then
    cp -r /allure_report/api_tests ./reports
    echo
    echo "Результат выполнения API тестов"
    cat ./reports/api_tests/widgets/summary.json
    echo
fi

#Чистим за собой
rm -rf OtusHomeAssignment01
rm -rf OtusHomeAssignment02
rm registry.yaml
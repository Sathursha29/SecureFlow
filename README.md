# SecureFlow

A hands-on DevSecOps lab. In the first exercise, I built a custom Nginx image and ran it alongside the default Nginx container on an Ubuntu VM.

![SecureFlow version 1.0 served by Nginx](docs/screenshots/site.webp)

## Run the custom site

From the repository root on a Linux machine with Docker Engine running, build the image and start a new container.

```bash
sudo docker build -t secureflow-web:v1 ./website
sudo docker run -d --name secureflow-custom -p 127.0.0.1:8081:80 secureflow-web:v1
```

Open [the local site](http://127.0.0.1:8081/) inside the VM. Look for **SecureFlow** and **Version 1.0**. If the container already exists and is stopped, use `sudo docker start secureflow-custom`.

## Verify the deployment

```bash
sudo docker ps
sudo docker logs --tail 10 secureflow-custom
```

After opening the page, check the log for a request to `/` with HTTP status 200.

| Container | Image | Ubuntu port | Container port |
| --- | --- | --- | --- |
| secureflow-web | nginx:alpine | 8080 | 80 |
| secureflow-custom | secureflow-web:v1 | 8081 | 80 |

![Docker output showing both Nginx containers running on separate loopback ports](docs/screenshots/containers.webp)

The default container on port 8080 is optional. Both servers listen on port 80 inside their own containers. Different host ports let me compare the pages side by side.

## What changes when the HTML changes?

The Dockerfile copies the page into the image at build time. Restarting the existing container keeps the same page. The next exercise is to build a second version and practise switching back to v1.

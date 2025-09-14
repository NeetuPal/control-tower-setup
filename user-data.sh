#!/bin/bash
# User data script for EC2 instance initialization
# This script runs when the instance first boots

# Update the system
yum update -y

# Install essential packages
yum install -y \
    git \
    curl \
    wget \
    unzip \
    htop \
    docker

# Start and enable Docker
systemctl start docker
systemctl enable docker

# Add ec2-user to docker group
usermod -a -G docker ec2-user

# Install Docker Compose
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
./aws/install
rm -rf awscliv2.zip aws/

# Create a simple status page
cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>EC2 Instance Status</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; background-color: #f4f4f4; }
        .container { background-color: white; padding: 20px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .status { color: #28a745; font-weight: bold; }
        .info { margin: 10px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 EC2 Instance Ready</h1>
        <p class="status">✅ Instance is running successfully!</p>
        <div class="info">
            <strong>Instance ID:</strong> <span id="instance-id">Loading...</span><br>
            <strong>Launch Time:</strong> <span id="launch-time"></span><br>
            <strong>Region:</strong> <span id="region">Loading...</span>
        </div>
    </div>
    
    <script>
        // Get instance metadata
        fetch('http://169.254.169.254/latest/meta-data/instance-id')
            .then(response => response.text())
            .then(data => document.getElementById('instance-id').textContent = data)
            .catch(() => document.getElementById('instance-id').textContent = 'N/A');
            
        document.getElementById('launch-time').textContent = new Date().toLocaleString();
        
        fetch('http://169.254.169.254/latest/meta-data/placement/region')
            .then(response => response.text())
            .then(data => document.getElementById('region').textContent = data)
            .catch(() => document.getElementById('region').textContent = 'N/A');
    </script>
</body>
</html>
EOF

# Install and configure nginx (optional web server)
amazon-linux-extras install nginx1 -y
systemctl start nginx
systemctl enable nginx

# Set up log rotation
cat > /etc/logrotate.d/custom-logs << 'EOF'
/var/log/user-data.log {
    daily
    rotate 7
    compress
    missingok
    notifempty
    create 644 root root
}
EOF

# Log completion
echo "$(date): User data script completed successfully" >> /var/log/user-data.log
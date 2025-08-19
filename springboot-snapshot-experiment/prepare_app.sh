#!/bin/bash
# 准备 Spring Boot 示例应用
set -euo pipefail

WORKDIR="./workdir"
APP_NAME="demo-springboot-app"
APP_DIR="$WORKDIR/$APP_NAME"
SPRING_VERSION="3.2.5"

mkdir -p "$WORKDIR"

if [ ! -d "$APP_DIR" ]; then
    echo "[INFO] Creating Spring Boot demo app..."
    mkdir -p "$APP_DIR/src/main/java/com/example/demo" "$APP_DIR/src/main/resources"
    cat > "$APP_DIR/pom.xml" <<POM
<project xmlns="http://maven.apache.org/POM/4.0.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>com.example</groupId>
    <artifactId>${APP_NAME}</artifactId>
    <version>1.0.0</version>
    <properties>
        <java.version>11</java.version>
        <spring.boot.version>${SPRING_VERSION}</spring.boot.version>
    </properties>
    <dependencies>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
            <version>${SPRING_VERSION}</version>
        </dependency>
    </dependencies>
    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
                <version>${SPRING_VERSION}</version>
                <configuration>
                    <mainClass>com.example.demo.DemoApplication</mainClass>
                </configuration>
            </plugin>
        </plugins>
    </build>
</project>
POM
    cat > "$APP_DIR/src/main/java/com/example/demo/DemoApplication.java" <<'JAVA'
package com.example.demo;
import org.springframework.boot.SpringApplication;import org.springframework.boot.autoconfigure.SpringBootApplication;
@SpringBootApplication
public class DemoApplication { public static void main(String[] args){ SpringApplication.run(DemoApplication.class,args);} }
JAVA
        cat > "$APP_DIR/src/main/java/com/example/demo/LoadController.java" <<'JAVA'
package com.example.demo;
import org.springframework.web.bind.annotation.*;import java.util.*;import java.util.concurrent.*;
@RestController
public class LoadController {
        private final Map<String,byte[]> cache=new ConcurrentHashMap<>();
        private static final int MAX_ENTRIES=50; // bound memory to avoid OOM / disk swapping
        private final Random rnd=new Random();
        @GetMapping("/alloc")
        public synchronized String alloc(@RequestParam(defaultValue="4") int mb,@RequestParam(defaultValue="true") boolean fill){
            // If cache full, remove an arbitrary (oldest) entry to keep memory bounded
            if(cache.size()>=MAX_ENTRIES){ Iterator<String> it=cache.keySet().iterator(); if(it.hasNext()){ cache.remove(it.next()); } }
            int bytes=mb*1024*1024; byte[] arr=new byte[bytes]; if(fill){Arrays.fill(arr,(byte)1);} cache.put(UUID.randomUUID().toString(),arr); return "allocated="+bytes+", entries="+cache.size(); }
        @PostMapping("/mutate")
        public synchronized String mutate(@RequestParam(defaultValue="1") int mb){
            int mutateBytes=mb*1024*1024; int touched=0; for(byte[] v: cache.values()){ if(v==null) continue; int len=Math.min(mutateBytes,v.length); for(int i=0;i<len;i++){ v[i]=(byte)(v[i]+1); } touched++; }
            return "mutated="+touched+", bytes_each="+mutateBytes; }
        @GetMapping("/compute")
        public long compute(@RequestParam(defaultValue="50000") int n){ long s=0; for(int i=1;i<=n;i++){ s+=i*Math.sqrt(i); } return s; }
        @GetMapping("/cacheSize")
        public int cacheSize(){ return cache.size(); }
        @DeleteMapping("/clear")
        public String clear(){ cache.clear(); System.gc(); return "cleared"; }
}
JAVA
    echo "server.port=0" > "$APP_DIR/src/main/resources/application.properties"
    echo "[INFO] Demo Spring Boot app created."
else
    echo "[INFO] App already exists: $APP_DIR"
fi

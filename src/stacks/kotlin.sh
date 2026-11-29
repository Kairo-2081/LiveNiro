# shellcheck shell=bash
# Kotlin desktop apps with Compose Multiplatform (org.jetbrains.compose), a single JVM module or
# the Kotlin Multiplatform template (composeApp with a jvm("desktop") target). Started with
# Gradle's run task, which the Compose plugin provides.

stack_setup() {
  # What Skia (through Skiko) loads on Linux.
  apt_install libgl1 libgl1-mesa-dri libx11-6 libxext6 libxrender1 libxtst6 libxi6 libxrandr2 \
    "libasound2t64|libasound2" fontconfig fonts-dejavu-core
  java_use "$(java_version)"
  # Software drawing: there is no GPU on CI. Append so existing JVM options (proxies, trust stores) survive.
  export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Dskiko.renderApi=SOFTWARE"
  if [ -f gradlew ]; then chmod +x gradlew; fi
}

kt_gradle() { if [ -f gradlew ]; then ./gradlew --no-daemon -q "$@"; else gradle --no-daemon -q "$@"; fi; }

stack_build() {
  # Compile only what the desktop app needs: the JVM module's classes, or the multiplatform
  # project's desktop (or jvm) target. Android and iOS targets in the same project are skipped.
  local tasks
  tasks="$(retry_network kt_gradle tasks --all 2>/dev/null | awk '{print $1}')"
  local t
  for t in compileKotlinDesktop compileKotlinJvm compileKotlin; do
    if grep -qE "(^|:)$t$" <<<"$tasks"; then
      retry_network kt_gradle "$t"
      return
    fi
  done
  retry_network kt_gradle classes
}

stack_run_command() {
  if [ -f gradlew ]; then echo "./gradlew --no-daemon -q run"; else echo "gradle --no-daemon -q run"; fi
}

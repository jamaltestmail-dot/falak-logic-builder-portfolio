#!/bin/bash

DEFAULT_APP_NAME="hr"
DEFAULT_MODULE_NAME="HR_SYSTEM"
DEFAULT_MODE="both"
DEFAULT_SWAGGER="./swagger.json"

# =========================
# التحقق من الوسائط مع القيم الافتراضية
# =========================
if [ "${#}" -lt 3 ]; then
  echo "⚠️ الاستخدام: ./create_screen.sh APP_NAME MODULE_NAME SCREEN_NAME [MODE] [SWAGGER_JSON_OR_URL] [--clean|-c]"
  echo ""
  echo "البارامترات بالترتيب:"
  echo "  APP_NAME      اسم التطبيق (مطلوب)"
  echo "  MODULE_NAME   اسم الموديول (مطلوب)"
  echo "  SCREEN_NAME   اسم الشاشة (مطلوب)"
  echo "  MODE          نوع الشاشة (اختياري - افتراضي: $DEFAULT_MODE)"
  echo "  SWAGGER       ملف أو رابط Swagger (اختياري - افتراضي: $DEFAULT_SWAGGER)"
  echo "  --clean|-c    تنظيف الملفات السابقة (اختياري)"
  echo ""
  echo "أمثلة:"
  echo "  ./create_screen.sh hr HR_SYSTEM WORK_FROM_HOME_POLICY"
  echo "  ./create_screen.sh hr HR_SYSTEM WORK_FROM_HOME_POLICY both ./swagger.json --clean"
  echo "  ./create_screen.sh admin SYSTEM USER_MANAGEMENT index --clean"
  echo ""
  echo "أنواع الشاشات المتاحة:"
  echo "  - index: شاشة قائمة بسيطة"
  echo "  - operation: شاشة عملية (إضافة/تعديل)"
  echo "  - details: شاشة تفاصيل"
  echo "  - tree: شاشة شجرة هرمية"
  echo "  - table: شاشة جدول بيانات"
  echo "  - tabbed: شاشة نماذج مع تبويبات"
  echo "  - combined: شاشة موحدة (عرض وتعديل في نفس الصفحة)"
  echo "  - both: index + operation"
  echo "  - all: جميع الأنواع"
  exit 1
fi

# تعيين القيم حسب الترتيب المطلوب
APP_NAME="$1"
MODULE_NAME="$2"
SCREEN_NAME="$3"
MODE="${4:-$DEFAULT_MODE}"
SWAGGER_INPUT="${5:-$DEFAULT_SWAGGER}"
CLEAN_FLAG="${6:-}" # --clean | -c | empty

# التحقق من وجود علامة التنظيف
if [ "$CLEAN_FLAG" = "--clean" ] || [ "$CLEAN_FLAG" = "-c" ]; then
    CLEAN_MODE=true
    DO_CLEAN=1
else
    CLEAN_MODE=false
    DO_CLEAN=0
fi

# =========================
# عرض القيم المحددة
# =========================
echo "📋 إعدادات إنشاء الشاشة:"
echo "  التطبيق: $APP_NAME"
echo "  الموديول: $MODULE_NAME"
echo "  اسم الشاشة: $SCREEN_NAME"
echo "  النوع: $MODE"
echo "  Swagger: $SWAGGER_INPUT"
echo "  تنظيف: $CLEAN_MODE"
echo ""

# =========================
# أدوات لازمة
# =========================
if ! command -v jq >/dev/null 2>&1; then
  echo "❌ jq غير مثبت. ثبّته: sudo apt-get install -y jq"
  exit 1
fi
command -v curl >/dev/null 2>&1 || true
command -v sed  >/dev/null 2>&1 || { echo "❌ sed غير متوفر"; exit 1; }
command -v awk  >/dev/null 2>&1 || true

# =========================
# مسارات مشتقة
# =========================
LOWER_APP=$(echo "$APP_NAME" | tr '[:upper:]' '[:lower:]')
LOWER_MODULE=$(echo "$MODULE_NAME" | tr '[:upper:]' '[:lower:]')
LOWER_SCREEN=$(echo "$SCREEN_NAME" | tr '[:upper:]' '[:lower:]')
BASE_ROUTES="app/routes"
INDEX_DIR="${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}._index"
OPERATION_DIR="${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}.\$operation.(\$id)._index"
DETAILS_DIR="${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}.details.(\$id)._index"
SHARED_DIR="${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}._shared"
SERVICES_PATH="app/services/${LOWER_SCREEN}.ts"
TYPES_PATH="app/types/${LOWER_SCREEN}.ts"
TMP_DIR=".create_screen_tmp"
mkdir -p "$TMP_DIR"

# =========================
# دوال مساعدة
# =========================
ensure_parent_dir(){ mkdir -p "$(dirname "$1")"; }
safe_rm_dir(){
  echo "[TRACE] محاولة حذف مجلد: $1"
  if [ -d "$1" ]; then rm -rf "$1" && echo "[TRACE] تم حذف $1"; else echo "[TRACE] $1 غير موجود"; fi
}
delete_file_if_exists(){
  echo "[TRACE] محاولة حذف ملف: $1"
  if [ -f "$1" ]; then rm -f "$1" && echo "[TRACE] تم حذف $1"; else echo "[TRACE] $1 غير موجود"; fi
}
clean_everything() {
  echo "🧹 تنظيف شامل قبل الإنشاء..."
  safe_rm_dir "$INDEX_DIR"
  safe_rm_dir "$OPERATION_DIR"
  safe_rm_dir "$DETAILS_DIR"
  safe_rm_dir "$SHARED_DIR"
  delete_file_if_exists "$SERVICES_PATH"
  delete_file_if_exists "$TYPES_PATH"
  echo "✅ تم الحذف الكامل."
}

# =========================
# دوال Swagger المحسنة
# =========================
# جلب Swagger (ملف/رابط)
fetch_swagger_file() {
  SWAGGER_FILE="$SWAGGER_INPUT"
  if echo "$SWAGGER_INPUT" | grep -q "^https\?://"; then
    if ! command -v curl >/dev/null 2>&1; then
      echo "❌ curl مطلوب لتحميل swagger من URL"
      exit 1
    fi
    echo "🌐 تحميل Swagger من URL..."
    SWAGGER_FILE="./swagger.json"
    if ! curl -fsSL "$SWAGGER_INPUT" -o "$SWAGGER_FILE"; then
      echo "⚠️ فشل التحميل من URL. سنكمل بتوليد ملفات مبدئية دون Swagger."
      SWAGGER_FILE=""
    fi
  fi
  if [ -n "${SWAGGER_FILE}" ] && [ ! -f "$SWAGGER_FILE" ]; then
    echo "⚠️ لم أعثر على Swagger في: $SWAGGER_FILE — سنكمل بتوليد ملفات مبدئية."
    SWAGGER_FILE=""
  fi
}

has_schemas(){
  echo "[TRACE] تحقق وجود ملف swagger: $SWAGGER_FILE"
  if [ ! -f "$SWAGGER_FILE" ]; then echo "[TRACE] swagger غير موجود"; return 1; fi
  jq -e '.components and .components.schemas and (.components.schemas|type=="object")' "$SWAGGER_FILE" >/dev/null 2>&1
  local res=$?
  echo "[TRACE] نتيجة تحقق jq: $res"
  return $res
}

# دالة لاكتشاف ما إذا كان الحقل من نوع ملف بناءً على مواصفات الـ schema
# دالة لاكتشاف ما إذا كان الحقل من نوع ملف بناءً على مواصفات الـ schema
# دالة محسنة للكشف عن حقول الملفات بناءً على البنية الجديدة
is_file_field() {
  local field_name="$1"
  local schema_json="$2"
  local swagger_file="$3"

  echo "[DEBUG] فحص حقل: $field_name" >&2

  # إذا كان الحقل يحتوي على لاحقة .path أو .file أو .operation، فهو جزء من حقل ملف
  if [[ "$field_name" == *".path" ]] || [[ "$field_name" == *".file" ]] || [[ "$field_name" == *".operation" ]] || [[ "$field_name" == *".index" ]]; then
    echo "[DEBUG] $field_name: حقل ملف (بناءً على اللاحقة)" >&2
    echo "true"
    return
  fi

  # استخراج الاسم الأساسي للحقل (بدون اللواحق)
  local base_field_name=$(echo "$field_name" | sed 's/\.\(path\|file\|operation\|index\)$//')

  # إذا تغير الاسم الأساسي، فهذا يعني أن الحقل الحالي هو جزء من مجموعة ملف
  if [ "$base_field_name" != "$field_name" ]; then
    echo "[DEBUG] $field_name: جزء من حقل ملف أساسي: $base_field_name" >&2
    echo "true"
    return
  fi

  # الفحص التقليدي للـ FileOperationModel
  if [ -z "$schema_json" ] || [ "$schema_json" = "null" ]; then
    echo "false"
    return
  fi

  # جلب تعريف الخاصية من الـ schema الحالي
  local prop_json
  prop_json=$(echo "$schema_json" | jq -c --arg key "$field_name" '.properties[$key] // {}' 2>/dev/null || echo "{}")

  # 1) الفحص الأساسي: إذا كان الحقل يشير مباشرة إلى FileOperationModel
  local field_ref
  field_ref=$(echo "$prop_json" | jq -r '.["$ref"] // empty' 2>/dev/null || true)
  
  if [ -n "$field_ref" ]; then
    local ref_name=$(echo "$field_ref" | sed 's|#/components/schemas/||')
    
    # الفحص الدقيق: فقط FileOperationModel
    if echo "$ref_name" | grep -qi 'FileOperationModel'; then
      echo "[DEBUG] $field_name: حقل ملف (FileOperationModel)" >&2
      echo "true"; return
    fi
  fi

  # 2) إذا كان نوع الحقل array، نفحص items لمعرفة ما إذا كان يشير إلى FileOperationModel
  local ptype
  ptype=$(echo "$prop_json" | jq -r '.type // empty' 2>/dev/null || true)
  
  if [ "$ptype" = "array" ]; then
    local items_ref
    items_ref=$(echo "$prop_json" | jq -r '.items?["$ref"] // empty' 2>/dev/null || true)
    
    if [ -n "$items_ref" ]; then
      local items_ref_name=$(echo "$items_ref" | sed 's|#/components/schemas/||')
      
      # الفحص الدقيق: فقط FileOperationModel
      if echo "$items_ref_name" | grep -qi 'FileOperationModel'; then
        echo "[DEBUG] $field_name: حقل ملف (Array of FileOperationModel)" >&2
        echo "true"; return
      fi
    fi
  fi

  # 3) إذا كان الحقل يحتوي على format binary
  local field_format
  field_format=$(echo "$prop_json" | jq -r '.format // empty' 2>/dev/null || true)
  
  if [ "$field_format" = "binary" ]; then
    echo "[DEBUG] $field_name: حقل ملف (binary format)" >&2
    echo "true"; return
  fi

  echo "[DEBUG] $field_name: ليس حقل ملف" >&2
  echo "false"
}

# =========================
# دوال محسنة لاستخراج الحقول من Create Endpoints بدلاً من Result Schemas
# =========================

# دالة للبحث عن schema الطلب في endpoint الإنشاء
find_create_request_schema() {
    local screen_name="$1"
    local module_name="$2"

    echo "[DEBUG] البحث عن Create endpoint لاستخراج schema الطلب: $screen_name في موديول: $module_name" >&2

    if [ ! -f "$SWAGGER_FILE" ]; then
        echo ""
        return 1
    fi

    # البحث عن endpoint الإنشاء - جرب طرق مختلفة متدرجة
    local create_endpoint=""

    # الطريقة الأولى: البحث المباشر عن Create + اسم الشاشة
    create_endpoint=$(jq -r --arg screen "$screen_name" --arg module "$module_name" '
        .paths | to_entries[] |
        select(.key | test("api/v1/" + $module + "/Create" + $screen + "$")) |
        .key
    ' "$SWAGGER_FILE" 2>/dev/null | head -1)

    # الطريقة الثانية: مسار كامل بدون موديول
    if [ -z "$create_endpoint" ]; then
        create_endpoint=$(jq -r --arg screen "$screen_name" '
            .paths | to_entries[] |
            select(.key | test("Create.*'"$screen"'"; "i")) |
            .key
        ' "$SWAGGER_FILE" 2>/dev/null | head -1)
    fi

    # الطريقة الثالثة: بحث بالاسم والمنشأ فقط
    if [ -z "$create_endpoint" ]; then
        create_endpoint=$(jq -r --arg screen "$screen_name" '
            .paths | to_entries[] |
            select(.key | test("'"$screen"'"; "i") and test("create"; "i")) |
            .key
        ' "$SWAGGER_FILE" 2>/dev/null | head -1)
    fi

    # الطريقة الرابعة: البحث في POST فقط
    if [ -z "$create_endpoint" ]; then
        create_endpoint=$(jq -r --arg screen "$screen_name" '
            .paths | to_entries[] |
            select(.key | test("'"$screen"'"; "i")) |
            select(.value.post != null) |
            .key
        ' "$SWAGGER_FILE" 2>/dev/null | head -1)
    fi

    if [ -z "$create_endpoint" ]; then
        echo "[DEBUG] لم يتم العثور على Create endpoint لـ $screen_name (جرب الطرق كلها)" >&2
        echo ""
        return 1
    fi

    echo "[DEBUG] ✅ تم العثور على Create endpoint: $create_endpoint" >&2

    # استخراج الـ requestBody schema
    local request_schema=""
    request_schema=$(jq -r --arg endpoint "$create_endpoint" '
        .paths[$endpoint].post.requestBody.content |
        (
            ."multipart/form-data".schema //
            ."application/json".schema //
            ."application/x-www-form-urlencoded".schema //
            empty
        )
    ' "$SWAGGER_FILE" 2>/dev/null)

    if [ -z "$request_schema" ] || [ "$request_schema" = "null" ]; then
        echo "[DEBUG] ⚠️ لم يتم العثور على requestBody schema في endpoint: $create_endpoint" >&2
        echo "[DEBUG] محتوى endpoint كامل:" >&2
        jq -r --arg endpoint "$create_endpoint" '.paths[$endpoint]' "$SWAGGER_FILE" 2>/dev/null >&2
        echo ""
        return 1
    fi

    echo "[DEBUG] ✅ تم استخراج requestBody schema من Create endpoint" >&2
    echo "$request_schema"
}

# دالة لاستخراج الحقول من schema الطلب (create endpoint)
# دالة محسنة لاستخراج الحقول من schema الطلب (create endpoint)
extract_fields_from_create_endpoint() {
    local request_schema="$1"
    local swagger_file="$2"

    echo "[DEBUG] استخراج الحقول من schema الطلب في Create endpoint" >&2

    if [ -z "$request_schema" ] || [ ! -f "$swagger_file" ]; then
        echo ""
        return 1
    fi

    local temp_file="$TMP_DIR/fields_from_create_$$.txt"
    > "$temp_file"

    # استخراج الحقول من الـ schema (inline)
    echo "$request_schema" | jq -r '.properties // {} | to_entries[] | [
        .key,
        (.value.type // "string"),
        (.value.format // ""),
        ((.value.enum // []) | join(",")),
        ""
    ] | @tsv' 2>/dev/null | \
    while IFS=$'\t' read -r field_name field_type field_format field_enum placeholder; do
        # تجاهل الحقول غير المهمة
        if echo "$field_name" | grep -qiE "^(Status|Title|MessageKey|ErrorKeys|Items|error|message)$"; then
            continue
        fi

        # تنظيف القيم
        field_name=$(echo "$field_name" | xargs)
        field_type=$(echo "$field_type" | xargs)
        field_format=$(echo "$field_format" | xargs)
        field_enum=$(echo "$field_enum" | xargs)

        # اكتشاف إذا كان حقل ملف
        is_file=$(is_file_field "$field_name" "$request_schema" "$swagger_file" 2>/dev/null || echo "false")

        # تحديد إذا كان حقل Foreign Key
        local is_foreign_key=false
        local fk_endpoint=""

        if [[ "$field_name" == *"_Id" ]] || [[ "$field_name" == *"_ID" ]] || [[ "$field_name" == *"Id" && "$field_name" != "Id" && "$field_name" != "id" ]]; then
            is_foreign_key=true
            fk_endpoint=$(find_foreign_key_service "$field_name" "$swagger_file")
            echo "[DEBUG] حقل Foreign Key من Create: $field_name -> $fk_endpoint" >&2
        fi

        # 🔥 التعديل المهم: تجميع حقول الملفات تحت اسم أساسي واحد
        local final_field_name="$field_name"
        if [ "$is_file" = "true" ]; then
            # استخراج الاسم الأساسي للحقل الملف (بدون اللواحق)
            final_field_name=$(echo "$field_name" | sed 's/\.\(path\|file\|operation\|index\)$//')
            echo "[DEBUG] تجميع حقل ملف: $field_name -> $final_field_name" >&2
        fi

        # إضافة الحقل للنتائج
        if [ "$is_foreign_key" = true ]; then
            echo "${final_field_name}:${field_type}:${field_format}:${field_enum}:${fk_endpoint}:${is_file}" >> "$temp_file"
        else
            echo "${final_field_name}:${field_type}:${field_format}:${field_enum}::${is_file}" >> "$temp_file"
        fi
    done

    # 🔥 إزالة التكرارات الناتجة عن تجميع حقول الملفات
    if [ -f "$temp_file" ] && [ -s "$temp_file" ]; then
        # استخدام awk لإزالة التكرارات مع الحفاظ على أول ظهور لكل حقل
        awk -F: '!seen[$1]++' "$temp_file" > "${temp_file}.dedup"
        mv "${temp_file}.dedup" "$temp_file"
        
        sort -u "$temp_file"
        rm -f "$temp_file"
    else
        rm -f "$temp_file"
        echo ""
        return 1
    fi
}

# =========================
# دوال Swagger محسنة للعثور على خدمات Foreign Keys
# =========================

# دالة للعثور على خدمة الـ GetAll المناسبة لحقل Foreign Key
find_foreign_key_service() {
    local field_name="$1"
    local swagger_file="$2"
    
    echo "[DEBUG] البحث عن خدمة Foreign Key للحقل: $field_name" >&2
    
    if [ ! -f "$swagger_file" ]; then
        echo ""
        return
    fi
    
    # استخراج اسم الجدول من اسم الحقل (مثال: EMPLOYEE_Id -> EMPLOYEE)
    local table_name=$(echo "$field_name" | sed 's/[_]Id$//' | sed 's/[_]ID$//' | sed 's/Id$//')
    
    echo "[DEBUG] اسم الجدول المستخرج: $table_name" >&2
    
    # البحث عن endpoints التي تطابق اسم الجدول
    local endpoints=$(jq -r --arg table "$table_name" '
        .paths | to_entries[] | 
        select(.key | test($table; "i")) |
        "\(.key)"
    ' "$swagger_file" 2>/dev/null)
    
    echo "[DEBUG] النقاط الطرفية المطابقة: $endpoints" >&2
    
    # محاولة العثور على endpoint GET مناسب
    local get_endpoint=$(echo "$endpoints" | grep -i "get" | head -1)
    
    if [ -n "$get_endpoint" ]; then
        echo "[DEBUG] تم العثور على endpoint: $get_endpoint" >&2
        echo "$get_endpoint"
        return
    fi
    
    # إذا لم نجد endpoint محدد، نبحث عن أي endpoint يحتوي على اسم الجدول
    local any_endpoint=$(echo "$endpoints" | head -1)
    
    if [ -n "$any_endpoint" ]; then
        echo "[DEBUG] استخدام endpoint بديل: $any_endpoint" >&2
        echo "$any_endpoint"
        return
    fi
    
    # إذا لم نجد أي endpoint، نستخدم اسم الجدول كمسار افتراضي
    echo "[DEBUG] استخدام المسار الافتراضي: /${table_name^^}" >&2
    echo "/${table_name^^}"
}

# دالة محسنة لاستخراج الحقول مع معلومات Foreign Keys
extract_schema_fields_with_fk() {
    local schema_name="$1"
    local swagger_file="$2"
    [ -f "$swagger_file" ] || return 1
    
    echo "[DEBUG] استخراج الحقول مع FK من schema: $schema_name" >&2
    
    # ملف مؤقت لتخزين النتائج
    local temp_file="$TMP_DIR/fields_with_fk_$$.txt"
    > "$temp_file"
    
    # دالة داخلية لاستخراج الحقول بشكل متكرر
    extract_fields_recursive() {
        local current_schema="$1"
        local depth="${2:-0}"
        local processed_schemas="${3:-}"
        
        # تجنب التداخل اللانهائي
        if [ "$depth" -gt 5 ]; then
            echo "[WARNING] تجاوز الحد الأقصى للعمق: $current_schema" >&2
            return
        fi
        
        # تجنب معالجة نفس الـ schema مرتين
        if echo "$processed_schemas" | grep -q "|$current_schema|"; then
            echo "[DEBUG] Schema $current_schema تم معالجته مسبقاً" >&2
            return
        fi
        processed_schemas="${processed_schemas}|${current_schema}|"
        
        echo "[DEBUG] معالجة schema: $current_schema (العمق: $depth)" >&2
        
        # استخراج الحقول من الـ schema الحالي
        local schema_data=$(jq -r --arg schema "$current_schema" '
            .components.schemas[$schema] // empty
        ' "$swagger_file")
        
        if [ -z "$schema_data" ]; then
            echo "[WARNING] Schema $current_schema غير موجود" >&2
            return
        fi
        
    # استخراج properties
    local properties=$(echo "$schema_data" | jq -r '.properties // empty')
    if [ -n "$properties" ] && [ "$properties" != "null" ]; then
      # إخراج كـ TSV لتجنّب مشاكل الاقتباس مع $ref
      echo "$properties" | jq -r 'to_entries[] | [ .key, (.value.type // "string"), (.value.format // ""), ((.value.enum // []) | join(",")), (.value["$ref"] // "") ] | @tsv' | \
      while IFS=$'\t' read -r field_name field_type field_format field_enum field_ref; do
                
        # تجاهل بعض الحقول الخاصة بالاستجابة (مستثنى Data لأننا نحاول فك التغليف إذا كان يحتوي على $ref)
        if echo "$field_name" | grep -qiE "^(Status|Title|MessageKey|ErrorKeys|Items|error|message)$"; then
          echo "[DEBUG] تجاهل حقل استجابة غير مهم: $field_name" >&2
          continue
        fi
                
        # إذا كان الحقل Data ولم يعطِ jq $ref (قد يكون items.$ref)، حاول استخراج $ref من schema_data
        if [ "$field_name" = "Data" ] && { [ -z "$field_ref" ] || [ "$field_ref" = "null" ]; }; then
          field_ref=$(echo "$schema_data" | jq -r --arg key "$field_name" '.properties[$key] | (.["$ref"] // .items["$ref"] // "")' 2>/dev/null || true)
        fi

        # معالجة الـ $ref إذا كان موجوداً
        if [ -n "$field_ref" ] && [ "$field_ref" != "null" ]; then
          local ref_schema=$(echo "$field_ref" | sed 's|#/components/schemas/||')
          echo "[DEBUG] الحقل $field_name يشير إلى schema: $ref_schema" >&2
          # إذا كان الـ schema المشار إليه عبارة عن enum (root enum array)، لا نحتاج للتعمق - نُصدِر القيم هنا
          local ref_enum
          # Try multiple places to find enum values: root enum, allOf enums, properties enums, nested props
          ref_enum=$(jq -r --arg r "$ref_schema" '
            def safe(v): (v // null);
            (
              safe(.components.schemas[$r].enum) //
              (.components.schemas[$r].allOf[]? | .enum) //
              (.components.schemas[$r].allOf[]? | .properties?[]? | .enum) //
              (.components.schemas[$r].properties?[]? | .enum) //
              null
            ) as $e |
            if $e == null then "" elif ($e | type) == "array" then ($e | join(",")) else "" end
          ' "$swagger_file" 2>/dev/null || true)
          if [ -n "$ref_enum" ] && [ "$ref_enum" != "" ]; then
            echo "[DEBUG] تم اكتشاف enum في schema المرجعي: $ref_schema -> $ref_enum" >&2
            # أضف الحقل مع enum بدلاً من التعمق
            echo "${field_name}:${field_type}:${field_format}:${ref_enum}:${fk_endpoint}" >> "$temp_file"
          else
            extract_fields_recursive "$ref_schema" $((depth + 1)) "$processed_schemas"
          fi
                else
                    # حقل عادي
                    if [ -n "$field_name" ] && [ "$field_name" != "null" ]; then
                        # تنظيف القيم
                        field_name=$(echo "$field_name" | xargs)
                        field_type=$(echo "$field_type" | xargs)
                        field_format=$(echo "$field_format" | xargs)
                        field_enum=$(echo "$field_enum" | xargs)
                        
                        # اكتشاف إذا كان الحقل من نوع ملف (file/image)
                        is_file=$(is_file_field "$field_name" "$schema_data" "$swagger_file" 2>/dev/null || echo "false")

                        # تحديد إذا كان حقل Foreign Key
                        local is_foreign_key=false
                        local fk_endpoint=""

                        if [[ "$field_name" == *"_Id" ]] || [[ "$field_name" == *"_ID" ]] || [[ "$field_name" == *"Id" && "$field_name" != "Id" && "$field_name" != "id" ]]; then
                            is_foreign_key=true
                            fk_endpoint=$(find_foreign_key_service "$field_name" "$swagger_file")
                            echo "[DEBUG] حقل Foreign Key: $field_name -> $fk_endpoint" >&2
                        fi

                        # إضافة الحقل للنتائج مع معلومات FK و is_file
                        if [ "$is_foreign_key" = true ]; then
                            echo "${field_name}:${field_type}:${field_format}:${field_enum}:${fk_endpoint}:${is_file}" >> "$temp_file"
                        else
                            echo "${field_name}:${field_type}:${field_format}:${field_enum}::${is_file}" >> "$temp_file"
                        fi

                        echo "[DEBUG] إضافة حقل: $field_name ($field_type) - FK: $is_foreign_key - isFile: $is_file" >&2
                    fi
                fi
            done
        fi
        
        # معالجة allOf إذا كان موجوداً
        local allof_data=$(echo "$schema_data" | jq -r '.allOf // empty')
        if [ -n "$allof_data" ] && [ "$allof_data" != "null" ]; then
            echo "[DEBUG] معالجة allOf في schema: $current_schema" >&2
            echo "$allof_data" | jq -r '.[] | select(.["$ref"] != null) | .["$ref"]' | while read -r ref; do
                local ref_schema=$(echo "$ref" | sed 's|#/components/schemas/||')
                extract_fields_recursive "$ref_schema" $((depth + 1)) "$processed_schemas"
            done
        fi
    }
    
    # بدء الاستخراج
    extract_fields_recursive "$schema_name" 0 ""
    
    # إرجاع النتائج مع إزالة التكرارات
    if [ -f "$temp_file" ]; then
        sort -u "$temp_file"
        rm -f "$temp_file"
    fi
}

# دالة رئيسية محسنة لاستخراج الحقول مع FK
# دالة رئيسية محسنة لاستخراج الحقول مع FK (مدمجة)
generate_schema_fields_with_fk(){
    [ -f "${SWAGGER_FILE}" ] || { echo ""; return; }

    echo "[DEBUG] بدء استخراج الحقول من Swagger لـ: $SCREEN_NAME ($MODULE_NAME)" >&2

    # 🎯 الطريقة المفضلة: استخراج الحقول من Create endpoint أولاً
    local request_schema=$(find_create_request_schema "$SCREEN_NAME" "$MODULE_NAME")

    if [ -n "$request_schema" ] && [ "$request_schema" != "null" ]; then
        echo "[DEBUG] ✅ تم العثور على Create endpoint schema - استخراج الحقول من request body" >&2
        local fields=$(extract_fields_from_create_endpoint "$request_schema" "$SWAGGER_FILE")

        if [ -n "$fields" ]; then
            echo "[DEBUG] ✅ تم استخراج الحقول من Create endpoint: $(echo "$fields" | wc -l) حقل" >&2
            echo "$fields"
            return 0
        else
            echo "[DEBUG] ⚠️ فشل استخراج الحقول من Create endpoint - الانتقال للطريقة الاحتياطية" >&2
        fi
    else
        echo "[DEBUG] ⚠️ لم يتم العثور على Create endpoint - استخدام result schema كخطة احتياطية" >&2
    fi

    # 🛡️ الطريقة الاحتياطية: استخراج من result schema
    local schema_name=$(best_data_schema_name)
    if [ -z "$schema_name" ]; then
        echo "[WARNING] لم يتم العثور على schema بيانات مناسب في swagger.json" >&2
        return 1
    fi

    echo "[DEBUG] استخدام result schema: $schema_name (كخطة احتياطية)" >&2

    # إذا كانت الـ schema عبارة عن ApiResponse wrapper تحتوي على Data -> $ref, نفك التغليف لاستخدام schema الداخلية
    local data_ref=$(jq -r --arg s "$schema_name" '.components.schemas[$s].properties.Data["$ref"] // .components.schemas[$s].properties.Data.items["$ref"] // empty' "$SWAGGER_FILE" 2>/dev/null || true)
    if [ -n "$data_ref" ]; then
        # تنظيف المسار لاسم الـ schema فقط
        data_ref=$(echo "$data_ref" | sed 's|#/components/schemas/||')
        echo "[DEBUG] فك تغليف ApiResponse -> استخدام schema داخلية: $data_ref" >&2
        schema_name="$data_ref"
    fi

    # محاولة اختيار schema أفضل
    local BEST_SCHEMA=$(jq -r --arg s "$SCREEN_NAME" '
      def props(n): (.components.schemas[n].properties? | keys | length) // 0;
      (
        [ .paths | to_entries[] | select(.key | test($s;"i")) | .value | .. | objects | .["$ref"]? // empty ]
        + [ .components.schemas | keys[] | select(test($s;"i")) | "#/components/schemas/" + . ]
      )
      | map(sub("^#/components/schemas/"; ""))
      | unique
      | map({ name: ., props: props(.) })
      | sort_by(-.props)
      | ( map(select(.name | test("Create";"i"))) + . )
      | .[0].name
    ' "$SWAGGER_FILE" 2>/dev/null || true)

    if [ -n "$BEST_SCHEMA" ] && [ "$BEST_SCHEMA" != "null" ]; then
        echo "[DEBUG] اخترت result schema أفضل للاستخراج: $BEST_SCHEMA" >&2
        schema_name="$BEST_SCHEMA"
    fi

    local fields=$(extract_schema_fields_with_fk "$schema_name" "$SWAGGER_FILE")

    if [ -n "$fields" ]; then
        echo "[DEBUG] ✅ تم استخراج الحقول من result schema كخطة احتياطية: $(echo "$fields" | wc -l) حقل" >&2
        echo "$fields"
    else
        echo "[WARNING] ❌ فشل استخراج الحقول حتى من result schema: $schema_name" >&2
        
        # 🆘 الطريقة الأخيرة: محاولة استخدام أي schema متاح
        echo "[DEBUG] 🔄 محاولة استخدام أي schema متاح كحل أخير..." >&2
        local fallback_schema=$(jq -r '.components.schemas | keys[0]' "$SWAGGER_FILE" 2>/dev/null | head -1)
        
        if [ -n "$fallback_schema" ] && [ "$fallback_schema" != "null" ]; then
            echo "[DEBUG] استخدام schema افتراضي: $fallback_schema" >&2
            local fallback_fields=$(extract_schema_fields_with_fk "$fallback_schema" "$SWAGGER_FILE")
            
            if [ -n "$fallback_fields" ]; then
                echo "[DEBUG] ✅ تم استخراج الحقول من schema افتراضي: $(echo "$fallback_fields" | wc -l) حقل" >&2
                echo "$fallback_fields"
                return 0
            fi
        fi
        
        return 1
    fi
}

# دالة رئيسية محسنة لاستخراج الحقول مع FK
generate_schema_fields_with_fk_v2(){
    [ -f "${SWAGGER_FILE}" ] || { echo ""; return; }

    echo "[DEBUG] بدء استخراج الحقول من Swagger لـ: $SCREEN_NAME ($MODULE_NAME)" >&2

    # 🎯 الطريقة الجديدة: استخراج الحقول من Create endpoint أولاً
    local request_schema=$(find_create_request_schema "$SCREEN_NAME" "$MODULE_NAME")

    if [ -n "$request_schema" ] && [ "$request_schema" != "null" ]; then
        echo "[DEBUG] ✅ تم العثور على Create endpoint schema - استخراج الحقول من request body" >&2
        local fields=$(extract_fields_from_create_endpoint "$request_schema" "$SWAGGER_FILE")

        if [ -n "$fields" ]; then
            echo "[DEBUG] ✅ تم استخراج الحقول من Create endpoint: $(echo "$fields" | wc -l) حقل" >&2
            echo "$fields"
            return 0
        fi
    fi

    # 🛡️ الطريقة التقليدية: استخراج من result schema كخطة احتياطية
    echo "[DEBUG] ⚠️ لم يتم العثور على Create endpoint - استخدام result schema كخطة احتياطية" >&2

    local schema_name=$(best_data_schema_name)
    if [ -z "$schema_name" ]; then
        echo "[WARNING] لم يتم العثور على schema بيانات مناسب في swagger.json" >&2
        return 1
    fi

    echo "[DEBUG] استخدام result schema: $schema_name (كخطة احتياطية)" >&2

    # محاولة اختيار schema أفضل
    BEST_SCHEMA=$(jq -r --arg s "$SCREEN_NAME" '
      def props(n): (.components.schemas[n].properties? | keys | length) // 0;
      (
        [ .paths | to_entries[] | select(.key | test($s;"i")) | .value | .. | objects | .["$ref"]? // empty ]
        + [ .components.schemas | keys[] | select(test($s;"i")) | "#/components/schemas/" + . ]
      )
      | map(sub("^#/components/schemas/"; ""))
      | unique
      | map({ name: ., props: props(.) })
      | sort_by(-.props)
      | ( map(select(.name | test("Create";"i"))) + . )
      | .[0].name
    ' "$SWAGGER_FILE" 2>/dev/null || true)

    if [ -n "$BEST_SCHEMA" ] && [ "$BEST_SCHEMA" != "null" ]; then
        echo "[DEBUG] اخترت result schema أفضل للاستخراج: $BEST_SCHEMA" >&2
        schema_name="$BEST_SCHEMA"
    else
        # كخطة احتياط إضافية: حاول فك تغليف ApiResponse.Data
        local data_ref
        data_ref=$(jq -r --arg s "$schema_name" '.components.schemas[$s].properties.Data["$ref"] // .components.schemas[$s].properties.Data.items["$ref"] // empty' "$SWAGGER_FILE" 2>/dev/null || true)
        if [ -n "$data_ref" ] && [ "$data_ref" != "null" ]; then
          data_ref=$(echo "$data_ref" | sed 's|#/components/schemas/||')
          echo "[DEBUG] فك تغليف ApiResponse -> استخدام result schema داخلية: $data_ref" >&2
          schema_name="$data_ref"
        fi
    fi

    local fields=$(extract_schema_fields_with_fk "$schema_name" "$SWAGGER_FILE")

    if [ -n "$fields" ]; then
        echo "[DEBUG] ✅ تم استخراج الحقول من result schema كخطة احتياطية: $(echo "$fields" | wc -l) حقل" >&2
        echo "$fields"
    else
        echo "[WARNING] ❌ فشل استخراج الحقول حتى من result schema: $schema_name" >&2
        return 1
    fi
}

# دالة محسنة لاستخراج اسم الـ schema المناسب للبيانات (ليس للرد)
best_data_schema_name(){
  [ -f "${SWAGGER_FILE}" ] || { echo ""; return; }
  
  echo "[DEBUG] البحث عن schema بيانات لـ: $SCREEN_NAME" >&2
  
  # استراتيجيات البحث المختلفة للعثور على schema البيانات (ليس schema الرد)
  local search_patterns=(
    # 1. البحث عن schema إنشائي (Create)
    "select(.key | test(\"Create.*${SCREEN_NAME}\"; \"i\"))"
    
    # 2. البحث عن schema تحديث (Update)  
    "select(.key | test(\"Update.*${SCREEN_NAME}\"; \"i\"))"
    
    # 3. البحث عن schema يتطابق تماماً مع اسم الشاشة
    "select(.key | test(\"^${SCREEN_NAME}$\"; \"i\"))"
    
    # 4. البحث عن schema يحتوي على اسم الشاشة
    "select(.key | test(\"${SCREEN_NAME}\"; \"i\"))"
    
    # 5. البحث عن schema يحتوي على FALAK_HR وليس ApiResponse
    "select(.key | contains(\"FALAK_HR\") and (.key | test(\"ApiResponse\") | not))"
    
    # 6. أي schema يحتوي على properties وليس ApiResponse
    "select(.value.properties != null and (.key | test(\"ApiResponse\") | not))"
  )
  
  for pattern in "${search_patterns[@]}"; do
    local schema=$(jq -r --arg screen "$SCREEN_NAME" "
      .components.schemas | to_entries[] | 
      $pattern |
      .key
    " "$SWAGGER_FILE" 2>/dev/null | head -1)
    
    if [ -n "$schema" ]; then
      echo "[DEBUG] تم العثور على schema بيانات باستخدام النمط: $pattern" >&2
      echo "$schema"
      return 0
    fi
  done
  
  # المحاولة الأخيرة: أول schema متوفر ليس ApiResponse
  local first_schema=$(jq -r '
    .components.schemas | to_entries[] | 
    select(.key | test("ApiResponse") | not) | 
    .key
  ' "$SWAGGER_FILE" 2>/dev/null | head -1)
  
  echo "[DEBUG] تم العثور على أول schema بيانات: $first_schema" >&2
  echo "$first_schema"
}

# =========================
# اختبار استخراج البيانات من Swagger
# =========================
test_swagger_extraction() {
  echo "🧪 اختبار استخراج البيانات من Swagger..."
  if [ -f "$SWAGGER_FILE" ] && has_schemas; then
    echo "[TEST] ملف Swagger موجود ويحتوي على schemas"
    
    # اختبار دالة best_data_schema_name
    local schema_name=$(best_data_schema_name)
    if [ -n "$schema_name" ]; then
      echo "[TEST] ✅ تم العثور على schema بيانات: $schema_name"
      
      # اختبار دالة extract_schema_fields_with_fk مباشرة
      echo "[TEST] اختبار استخراج الحقول مع FK مباشرة..."
      local direct_fields=$(extract_schema_fields_with_fk "$schema_name" "$SWAGGER_FILE")
      if [ -n "$direct_fields" ]; then
        echo "[TEST] ✅ استخراج مباشر ناجح - عدد الحقول: $(echo "$direct_fields" | wc -l)"
        echo "[TEST] عينة من الحقول المستخرجة مع FK:"
        echo "$direct_fields" | head -10
      else
        echo "[TEST] ❌ فشل في الاستخراج المباشر مع FK"
      fi
      
      # اختبار دالة generate_schema_fields_with_fk
      echo "[TEST] اختبار دالة generate_schema_fields_with_fk..."
      local fields=$(generate_schema_fields_with_fk)
      if [ $? -eq 0 ] && [ -n "$fields" ]; then
        echo "[TEST] ✅ تم استخراج الحقول مع FK بنجاح"
        echo "[TEST] عدد الحقول: $(echo "$fields" | wc -l)"
        echo "[TEST] جميع الحقول المستخرجة مع FK:"
        echo "$fields"
      else
        echo "[TEST] ❌ فشل في استخراج الحقول عبر generate_schema_fields_with_fk"
      fi
    else
      echo "[TEST] ❌ لم يتم العثور على schema بيانات مناسب"
      # طباعة بعض schemas المتاحة
      echo "[TEST] schemas المتاحة (أول 10):"
      jq -r '.components.schemas | keys[0:10][]' "$SWAGGER_FILE" 2>/dev/null | head -10 || echo "لا توجد schemas"
    fi
  else
    echo "[TEST] ❌ ملف Swagger غير موجود أو لا يحتوي على schemas"
    if [ -f "$SWAGGER_FILE" ]; then
      echo "[TEST] معلومات عن ملف swagger.json:"
      echo "[TEST] حجم الملف: $(wc -l < "$SWAGGER_FILE") سطر"
      echo "[TEST] بنية الملف الرئيسية:"
      jq -r 'keys' "$SWAGGER_FILE" 2>/dev/null | head -5 || echo "عدم قدرة على قراءة JSON"
    else
      echo "[TEST] ملف swagger.json غير موجود في: $SWAGGER_FILE"
    fi
  fi
  echo ""
}

# =========================
# جلب Swagger
# =========================
fetch_swagger_file

# =========================
# تحميل metadata (إذا وُجدت) من المتغير البيئي SCREEN_METADATA أو من مجلد .screen_metadata
# =========================
METADATA_FILE=""
METADATA_JSON=""
load_screen_metadata() {
  # افضّل استخدام المتغير البيئي الممرّر من الـ runner
  if [ -n "${SCREEN_METADATA:-}" ] && [ -f "${SCREEN_METADATA}" ]; then
    METADATA_FILE="${SCREEN_METADATA}"
  else
    # fallback إلى المسار المحلي المتوقع
    local candidate=".screen_metadata/${MODULE_NAME}::${SCREEN_NAME}.json"
    if [ -f "$candidate" ]; then
      METADATA_FILE="$candidate"
    fi
  fi

  if [ -n "$METADATA_FILE" ] && [ -f "$METADATA_FILE" ]; then
    echo "[TRACE] وجد ملف metadata: $METADATA_FILE"
    METADATA_JSON=$(cat "$METADATA_FILE" 2>/dev/null || true)
  else
    echo "[TRACE] لا يوجد ملف metadata مرفق" >&2
    METADATA_JSON=""
  fi
}

# قراءة خاصية من metadata لحقل معين
metadata_get() {
  # $1 = field name, $2 = property (visible, label, options, defaultValue, widget, required)
  if [ -z "$METADATA_JSON" ]; then
    echo ""
    return
  fi
  local field="$1"
  local prop="$2"
  echo "$METADATA_JSON" | jq -r --arg f "$field" --arg p "$prop" 'if .[$f] and .[$f][$p] != null then .[$f][$p] else "" end' 2>/dev/null || echo ""
}

load_screen_metadata

# =========================
# Shared Schema محسن مع معلومات Foreign Keys
# =========================
create_shared_schema(){
  echo "🧩 إنشاء shared schema مع Foreign Keys..."
  local SCHEMA_NAME=""
  local FIELDS=""
  
  # محاولة الحصول على schema من swagger
  if [ -f "$SWAGGER_FILE" ] && has_schemas; then 
    SCHEMA_NAME="$(best_data_schema_name)"
    if [ -n "$SCHEMA_NAME" ]; then
      echo "[DEBUG] اسم الـ schema المختار: $SCHEMA_NAME"
      FIELDS="$(generate_schema_fields_with_fk || echo "")"
      echo "[DEBUG] الحقول المستخرجة مع FK:"
      echo "$FIELDS"
    else
      echo "[WARNING] لم يتم العثور على schema مناسب في swagger.json - سيتم إنشاء schema افتراضي"
    fi
  else
    echo "[WARNING] ملف swagger غير موجود أو لا يحتوي على schemas - سيتم إنشاء schema افتراضي"
  fi
  
  mkdir -p "$SHARED_DIR"
  local GEN="$SHARED_DIR/schema.generated.ts"
  ensure_parent_dir "$GEN"
  cat > "$GEN" << EOF
// ⚠️ ملف مُنشأ تلقائياً من create_screen.sh
export type FieldDef = { 
  name: string; 
  type: string; 
  enum?: string[]; 
  format?: string;
  isFile?: boolean;
  isForeignKey?: boolean;
  foreignKeyConfig?: {
    displayField: string;
    valueField: string;
    endpoint?: string;
  }
};

export const FIELDS: FieldDef[] = [
EOF
  if [ -n "$FIELDS" ]; then
    while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
      
      # تحديد إذا كان حقل Foreign Key
      local is_foreign_key=false
      local foreign_key_config=""
      
      if [ -n "$fk_endpoint" ]; then
        is_foreign_key=true
        foreign_key_config="{
          displayField: 'Name',
          valueField: 'Id',
          endpoint: '$fk_endpoint'
        }"
      elif [[ "$fname" == *"_Id" ]] || [[ "$fname" == *"_ID" ]] || [[ "$fname" == *"Id" && "$fname" != "Id" && "$fname" != "id" ]]; then
        is_foreign_key=true
        local table_name=$(echo "$fname" | sed 's/[_]Id$//' | sed 's/[_]ID$//' | sed 's/Id$//')
        foreign_key_config="{
          displayField: 'Name',
          valueField: 'Id',
          endpoint: '/${table_name^^}'
        }"
      fi
      
  if [ -n "$fenum" ] && [ "$fenum" != "empty" ] && [ "$fenum" != "null" ] && [ -n "$fenum" ]; then
        # معالجة enum values
        enum_ts=$(echo "$fenum" | sed 's/[][]//g' | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed 's/^/"/;s/$/"/' | tr '\n' ',' | sed 's/,$//')
  echo "  { name: \"$fname\", type: \"$ftype\", enum: [${enum_ts}], format: \"$fformat\", isForeignKey: $is_foreign_key, isFile: ${is_file:-false}, foreignKeyConfig: $foreign_key_config }," >> "$GEN"
      else
  echo "  { name: \"$fname\", type: \"$ftype\", format: \"$fformat\", isForeignKey: $is_foreign_key, isFile: ${is_file:-false}, foreignKeyConfig: $foreign_key_config }," >> "$GEN"
      fi
    done << EOF
 $FIELDS
EOF
  else
    cat >> "$GEN" << 'EOF'
  { name: "id", type: "string", isForeignKey: false },
  { name: "name", type: "string", isForeignKey: false },
  { name: "isActive", type: "boolean", isForeignKey: false },
EOF
  fi
  cat >> "$GEN" << EOF
];
EOF
  echo "✅ shared/schema.generated.ts (مع Foreign Keys)"
}

# =========================
# Types (من Swagger)
# =========================
create_types_file() {
  echo "📝 إنشاء types من Swagger..."
  local SCHEMA_NAME=""
  local FIELDS=""
  
  # محاولة الحصول على schema من swagger
  if [ -f "$SWAGGER_FILE" ] && has_schemas; then 
    SCHEMA_NAME="$(best_data_schema_name)"
    if [ -n "$SCHEMA_NAME" ]; then
      echo "[DEBUG] اسم الـ schema المختار (types): $SCHEMA_NAME"
      FIELDS="$(generate_schema_fields_with_fk || echo "")"
      echo "[DEBUG] الحقول المستخرجة (types):"
      echo "$FIELDS"
    else
      echo "[WARNING] لم يتم العثور على schema مناسب في swagger.json - سيتم إنشاء types افتراضي"
    fi
  else
    echo "[WARNING] ملف swagger غير موجود أو لا يحتوي على schemas - سيتم إنشاء types افتراضي"
  fi
  
  [ -f "$TYPES_PATH" ] && rm -f "$TYPES_PATH"
  ensure_parent_dir "$TYPES_PATH"
  {
    echo "/* eslint-disable */"
    echo "// ⚠️ ملف مُنشأ تلقائياً: Types من swagger"
    echo ""
    echo "export type ${SCREEN_NAME} = {"
    # إذا كانت الحقول موجودة فعلاً، أضفها كلها
    if [ -n "$FIELDS" ]; then
      while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
        # تجاهل الحقول الفارغة أو غير المعرفة
        if [ -z "$fname" ] || [ "$fname" = "null" ]; then continue; fi
        
        # تحويل نوع swagger إلى typescript
        case "$ftype" in
          integer) ts_type="number" ;;
          number) ts_type="number" ;;
          boolean) ts_type="boolean" ;;
          array) ts_type="any[]" ;;
          object) ts_type="Record<string, any>" ;;
          *) ts_type="string" ;;
        esac
        
        # إذا كانت هناك خيارات في الميتاداتا، استخدمها لإنشاء union من القيم بدلاً من النوع العام
        meta_opts=$(metadata_get "$fname" "options" 2>/dev/null || true)
        if [ -n "$meta_opts" ] && [ "$meta_opts" != "null" ]; then
          # حاول استخراج القيم إلى سلسلة مفصولة
          union_vals=$(echo "$meta_opts" | jq -r '.[]' 2>/dev/null | sed -e 's/^/\"/' -e 's/$/\"/' | tr '\n' '|' | sed 's/|$//' )
          if [ -n "$union_vals" ]; then
            echo "  $fname?: $union_vals"
            continue
          fi
        fi

        # إذا كان لدينا enum مشتق من الـ schema المرجعي أو من swagger، أنشئ union من القيم
        # If fenun is not present, try to resolve from swagger by checking if the property is a $ref
        if ( [ -z "$fenum" ] || [ "$fenum" = "" ] || [ "$fenum" = "null" ] ); then
          # attempt to find a $ref in the swagger for this property and read its enum
          if [ -n "$SCHEMA_NAME" ] && [ -f "$SWAGGER_FILE" ]; then
            prop_ref=$(jq -r --arg s "$SCHEMA_NAME" --arg f "$fname" '.components.schemas[$s].properties[$f]["$ref"] // .components.schemas[$s].properties[$f].items["$ref"] // empty' "$SWAGGER_FILE" 2>/dev/null || true)
            if [ -n "$prop_ref" ] && [ "$prop_ref" != "" ]; then
              # strip #/components/schemas/
              ref_name=$(echo "$prop_ref" | sed 's|#/components/schemas/||')
              # try multiple places for enum on the referenced schema
              ref_enum=$(jq -r --arg r "$ref_name" '
                def safe(v): (v // null);
                (
                  safe(.components.schemas[$r].enum) //
                  (.components.schemas[$r].allOf[]? | .enum) //
                  (.components.schemas[$r].allOf[]? | .properties?[]? | .enum) //
                  (.components.schemas[$r].properties?[]? | .enum) //
                  null
                ) as $e |
                if $e == null then "" elif ($e | type) == "array" then ($e | join(",")) else "" end
              ' "$SWAGGER_FILE" 2>/dev/null || true)
              if [ -n "$ref_enum" ] && [ "$ref_enum" != "" ]; then
                fenum="$ref_enum"
              fi
            fi
          fi
        fi

        if [ -n "$fenum" ] && [ "$fenum" != "" ] && [ "$fenum" != "null" ]; then
          # تنظيف وتحويل إلى union من string literals
          union_from_schema=$(echo "$fenum" | sed 's/[][]//g' | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed -e 's/^/"/' -e 's/$/"/' | tr '\n' '|' | sed 's/|$//')
          if [ -n "$union_from_schema" ]; then
            echo "  $fname?: $union_from_schema"
          else
            echo "  $fname?: $ts_type // enum: $fenum"
          fi
        else
          echo "  $fname?: $ts_type"
        fi
      done << EOF
 $FIELDS
EOF
    else
      # إذا لم توجد حقول في swagger، أضف حقول افتراضية مفيدة
      echo "  id?: string"
      echo "  name?: string"
      echo "  isActive?: boolean"
      echo "  [key: string]: any"
    fi
    echo "}"
    echo ""
  } > "$TYPES_PATH"
  echo "✅ types: $TYPES_PATH (من swagger)"
}

# =========================
# Service (هيكلية جديدة مع معالجة أخطاء محسنة وخدمات Foreign Keys)
# =========================
create_service_file() {
  echo "🛠️ إنشاء service (هيكلية جديدة مع معالجة أخطاء محسنة وخدمات Foreign Keys)..."
  [ -f "$SERVICES_PATH" ] && rm -f "$SERVICES_PATH"
  ensure_parent_dir "$SERVICES_PATH"
  cat > "$SERVICES_PATH" << EOF
import { client } from '@/lib/client';
import type { ${SCREEN_NAME}, Res, ResList } from '@/types';

export class ${SCREEN_NAME}Service {
  private baseUrl = '/api/v1/${MODULE_NAME}';

  /**
   * الحصول على جميع العناصر
   * @returns وعد بقائمة العناصر أو خطأ
   */
  public async getAll(params?: any): Promise<ResList<${SCREEN_NAME}[]>> {
    try {
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/GetAll${SCREEN_NAME}\`,
        {
          body: {
            ids: [],
            search: params?.search || '',
            filters: {
              condition: 'OR'
            },
            pageIndex: params?.pageIndex || 0,
            pageSize: params?.pageSize || 10
          }
        }
      );
      
      // التحقق من وجود أخطاء
      if (error) {
        console.error('خطأ في getAll:', error);
        return { error: error.message || 'حدث خطأ أثناء جلب البيانات' };
      }
      
      // التحقق من وجود البيانات
      if (!data) {
        return { error: 'لا توجد بيانات متاحة' };
      }
      
      return data;
    } catch (err) {
      console.error('استثناء في getAll:', err);
      return { error: 'حدث خطأ غير متوقع' };
    }
  }

  /**
   * الحصول على عنصر واحد بالمعرف
   * @param id معرف العنصر
   * @returns وعد بالعنصر المطلوب أو خطأ
   */
  public async getOne(id: string): Promise<Res<${SCREEN_NAME}>> {
    try {
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/GetById${SCREEN_NAME}\`,
        {
          body: {
            Id: id
          }
        }
      );
      
      // التحقق من وجود أخطاء
      if (error) {
        console.error('خطأ في getOne:', error);
        return { error: error.message || 'حدث خطأ أثناء جلب البيانات' };
      }
      
      // التحقق من وجود البيانات
      if (!data?.Data) {
        return { error: 'العنصر المطلوب غير موجود' };
      }
      
      return data.Data;
    } catch (err) {
      console.error('استثناء في getOne:', err);
      return { error: 'حدث خطأ غير متوقع' };
    }
  }

  /**
   * إضافة عنصر جديد
   * @param payload بيانات العنصر الجديد
   * @returns وعد بالعنصر المضاف أو خطأ
   */
  public async add(payload: ${SCREEN_NAME}): Promise<Res<${SCREEN_NAME}>> {
    try {
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/Create${SCREEN_NAME}\`,
        {
          body: payload
        }
      );
      
      // التحقق من وجود أخطاء
      if (error) {
        console.error('خطأ في add:', error);
        return { error: error.message || 'حدث خطأ أثناء إضافة العنصر' };
      }
      
      // التحقق من وجود البيانات
      if (!data) {
        return { error: 'فشلت عملية الإضافة' };
      }
      
      return data;
    } catch (err) {
      console.error('استثناء في add:', err);
      return { error: 'حدث خطأ غير متوقع' };
    }
  }

  /**
   * تحديث عنصر موجود
   * @param id معرف العنصر
   * @param payload البيانات الجديدة
   * @returns وعد بالعناصر المحدثة أو خطأ
   */
  public async update(id: string, payload: ${SCREEN_NAME}): Promise<Res<${SCREEN_NAME}[]>> {
    try {
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/Update${SCREEN_NAME}\`,
        {
          body: {
            Id: id,
            ...payload
          }
        }
      );
      
      // التحقق من وجود أخطاء
      if (error) {
        console.error('خطأ في update:', error);
        return { error: error.message || 'حدث خطأ أثناء تحديث العنصر' };
      }
      
      // التحقق من وجود البيانات
      if (!data) {
        return { error: 'فشلت عملية التحديث' };
      }
      
      return data;
    } catch (err) {
      console.error('استثناء في update:', err);
      return { error: 'حدث خطأ غير متوقع' };
    }
  }

  /**
   * حذف عنصر
   * @param id معرف العنصر
   * @returns وعد بالعناصر المتبقية أو خطأ
   */
  public async delete(id: string): Promise<Res<${SCREEN_NAME}[]>> {
    try {
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/Delete${SCREEN_NAME}\`,
        {
          body: {
            Id: id
          }
        }
      );
      
      // التحقق من وجود أخطاء
      if (error) {
        console.error('خطأ في delete:', error);
        return { error: error.message || 'حدث خطأ أثناء حذف العنصر' };
      }
      
      // التحقق من وجود البيانات
      if (!data) {
        return { error: 'فشلت عملية الحذف' };
      }
      
      return data;
    } catch (err) {
      console.error('استثناء في delete:', err);
      return { error: 'حدث خطأ غير متوقع' };
    }
  }

EOF

  # إضافة خدمات Foreign Keys بناءً على الحقول
  if [ -f "$SWAGGER_FILE" ] && has_schemas; then
    local FIELDS=$(generate_schema_fields_with_fk || echo "")
    
    if [ -n "$FIELDS" ]; then
      echo "$FIELDS" | while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
        # تجاهل حقل ID الأساسي
        if [[ "$fname" =~ ^[Ii]d$ ]]; then
          continue
        fi
        
        # تحديد إذا كان حقل Foreign Key
        if [[ "$fname" == *"_Id" ]] || [[ "$fname" == *"_ID" ]] || [[ "$fname" == *"Id" && "$fname" != "Id" && "$fname" != "id" ]]; then
          # استخراج اسم الجدول من اسم الحقل
          local table_name=$(echo "$fname" | sed 's/[_]Id$//' | sed 's/[_]ID$//' | sed 's/Id$//')
          local service_method="get${table_name}s"
          
          # إذا لم يكن هناك endpoint محدد، نستخدم اسم الجدول
          if [ -z "$fk_endpoint" ]; then
            fk_endpoint="/${table_name^^}"
          fi
          
          # إضافة خدمة Foreign Key
          cat >> "$SERVICES_PATH" << EOF
  /**
   * جلب خيارات ${table_name} لحقل ${fname}
   * @param filters فلاتر البحث (اختياري)
   * @param search نص البحث (اختياري)
   * @returns وعد بقائمة الخيارات
   */
  public async ${service_method}(filters?: any, search?: string): Promise<any[]> {
    try {
      // 🔹 بناء الفلاتر (rules)
      const rules: any[] = [];

      // 🔹 إضافة الفلاتر المرسلة
      if (filters) {
        Object.keys(filters).forEach(key => {
          if (filters[key]) {
            rules.push({
              field: key,
              operator: "EQ",
              value: filters[key],
              entity: ""
            });
          }
        });
      }

      // 🔹 بناء الطلب بالهيكل الجديد
      const body = {
        request: {
          ids: [],
          search: search || '',
          filters: {
            condition: "AND",
            rules: rules
          },
          pageIndex: 0,
          pageSize: 1000,
          orderBy: 'NAME',
          orderDirection: 'ASC'
        }
      };

      // 🔹 تنفيذ الطلب
      const { data, error } = await client.POST(
        \`\${this.baseUrl}/GetAll${table_name}\`,
        { body }
      );

      // 🔹 التحقق من الأخطاء
      if (error) {
        console.error("خطأ في ${service_method}:", error);
        return [];
      }

      // 🔹 التحقق من نجاح الاستجابة
      if (data?.Status === 200 && data?.Data?.ITEMS) {
        return data.Data.ITEMS;
      } else {
        console.error("خطأ في الاستجابة:", data);
        return [];
      }
    } catch (err) {
      console.error("استثناء في ${service_method}:", err);
      return [];
    }
  }

EOF
        fi
      done
    fi
  fi

  cat >> "$SERVICES_PATH" << EOF
}

EOF
  echo "✅ service: $SERVICES_PATH (هيكلية جديدة مع معالجة أخطاء محسنة وخدمات Foreign Keys)"
}

# دالة لتحديث ملف types/index.ts
update_types_index() {
  local TYPES_INDEX="app/types/index.ts"
  
  if [ -f "$TYPES_INDEX" ]; then
    # التحقق من وجود الـ export بالفعل
    if ! grep -q "export.*${SCREEN_NAME}" "$TYPES_INDEX"; then
      # إضافة الـ export في نهاية الملف
      echo "" >> "$TYPES_INDEX"
      echo "// ${SCREEN_NAME} types" >> "$TYPES_INDEX"
      echo "export type { ${SCREEN_NAME}} from './${LOWER_SCREEN}'" >> "$TYPES_INDEX"
      echo "✅ تم تحديث types/index.ts"
    else
      echo "✅ types/index.ts يحتوي بالفعل على ${SCREEN_NAME}"
    fi
  else
    echo "⚠️ ملف types/index.ts غير موجود"
  fi
}

# دالة لتحديث ملف services/index.ts
update_services_index() {
  local SERVICES_INDEX="app/services/index.ts"
  
  if [ -f "$SERVICES_INDEX" ]; then
    # التحقق من وجود الـ import والـ export بالفعل
    if ! grep -q "import.*${SCREEN_NAME}Service" "$SERVICES_INDEX"; then
      # إضافة الـ import
      sed -i "/import { client }/a import { ${SCREEN_NAME}Service } from './${LOWER_SCREEN}'" "$SERVICES_INDEX"
    fi
    
    if ! grep -q "export.*${LOWER_SCREEN}Service" "$SERVICES_INDEX"; then
      # إضافة الـ export
      echo "" >> "$SERVICES_INDEX"
      echo "// ${SCREEN_NAME} service" >> "$SERVICES_INDEX"
      echo "export const ${LOWER_SCREEN}Service = new ${SCREEN_NAME}Service(client)" >> "$SERVICES_INDEX"
      echo "✅ تم تحديث services/index.ts"
    else
      echo "✅ services/index.ts يحتوي بالفعل على ${SCREEN_NAME}Service"
    fi
  else
    echo "⚠️ ملف services/index.ts غير موجود"
  fi
}
# =========================
# دالة لإنشاء مكونات منفصلة لحقول الملفات
# =========================
create_file_field_component() {
  local field_name="$1"
  local field_label="$2"
  
  local component_file="$OPERATION_DIR/components/${field_name}.tsx"
  
  # إنشاء المكون المنفصل لحقل الملف
  cat > "$component_file" << EOF
import { Controller, useFormContext } from 'react-hook-form'
import { useObserve } from '@tawr/state'
import { globalStore } from '@/stores/global'
import { ImageUpload } from '@reactive/ui'
import { valid } from '@/stores/valedcontent'

export function ${field_name}() {
  const [translation] = useObserve(() => [globalStore.translations.value])
  const trans = translation?.${SCREEN_NAME}?.${field_name}
  const { control } = useFormContext()

  return (
    <Controller
      name="${field_name}"
      control={control}
      rules={{ required: valid.file + trans }}
      render={({ field, fieldState: { error } }) => {
        return (
          <ImageUpload
            id={"${field_name}"}
            label={trans}
            error={error?.message}
            value={field.value}
            onChange={(value: any) => field.onChange(value)}
            onBlur={field.onBlur}
          />
        )
      }}
    />
  )
}
EOF

  echo "[DEBUG] تم إنشاء مكون منفصل لحقل الملف: $component_file" >&2
}
# =========================
# دالة مساعدة محسنة لإنشاء حقول مع خدمات Foreign Keys - بدون مكون منفصل
# =========================
# =========================
# دالة مساعدة محسنة لإنشاء حقول مع خدمات Foreign Keys - بدون مكون منفصل
# =========================
render_field_with_fk_service() {
  local fname="$1"
  local ftype="$2"
  local fenum="$3"
  local fformat="$4"
  local fk_endpoint="$5"
  local is_file="$6"
  
  # تحقق من وجود metadata وقراءة خصائص الحقل
  local meta_visible=$(metadata_get "$fname" "visible" 2>/dev/null || true)
  local meta_label=$(metadata_get "$fname" "label" 2>/dev/null || true)
  local meta_options_raw=$(metadata_get "$fname" "options" 2>/dev/null || true)
  local meta_widget=$(metadata_get "$fname" "widget" 2>/dev/null || true)
  # support new metadata key used by the UI
  local meta_widget_type=$(metadata_get "$fname" "widgetType" 2>/dev/null || true)
  # determine if meta_options_raw is a JSON array with length > 0
  local meta_options_count=0
  if [ -n "$meta_options_raw" ] && [ "$meta_options_raw" != "null" ]; then
    meta_options_count=$(echo "$meta_options_raw" | jq 'if type=="array" then length else 0 end' 2>/dev/null || echo 0)
  fi
  local meta_default=$(metadata_get "$fname" "defaultValue" 2>/dev/null || true)

  # إذا كانت visible محددة بصيغة false، نتجاوز إنشاء الكود للحقل تماماً
  if [ "$meta_visible" = "false" ] || [ "$meta_visible" = "0" ]; then
    echo "[TRACE] تخطي الحقل حسب metadata (visible=false): $fname" >&2
    return
  fi

  echo "[DEBUG] فحص حقل: $fname, is_file=$is_file, fformat=$fformat" >&2

  # إذا كان الحقل معرفاً كحقل ملف (FileOperationModel)، استخدم المكون المنفصل
  if [ "${is_file}" = "true" ]; then
    echo "[DEBUG] استخدام مكون منفصل لحقل الملف: $fname" >&2
    
    # استخدام المكون المنفصل في الفورم
    cat << EOF
            {/* حقل ${fname} - ملف/صورة (FileOperationModel) */}
            <${fname} />
EOF
    return
  fi

  # إذا لم نعثر على enum ممرّر (fenum) حاول تَحديده من swagger مباشرة (property.enum أو items.enum أو $ref)
  if ( [ -z "$fenum" ] || [ "$fenum" = "null" ] ); then
    if [ -f "$SWAGGER_FILE" ]; then
      local schema_name=$(best_data_schema_name)
      if [ -n "$schema_name" ]; then
        # حاول قراءة enum مباشرة من property
        prop_enum=$(jq -r --arg s "$schema_name" --arg f "$fname" '
          def safe(v): (v // null);
          (
            safe(.components.schemas[$s].properties[$f].enum) //
            safe(.components.schemas[$s].properties[$f].items?.enum) //
            empty
          ) as $e |
          if $e == null then "" elif ($e | type) == "array" then ($e | join(",")) else "" end
        ' "$SWAGGER_FILE" 2>/dev/null || true)

        if [ -n "$prop_enum" ] && [ "$prop_enum" != "" ]; then
          fenum="$prop_enum"
          echo "[TRACE] تم استنتاج enum من property: $fname -> $fenum" >&2
        else
          # حاول العثور على $ref ثم قراءة enum من schema المرجعي
          prop_ref=$(jq -r --arg s "$schema_name" --arg f "$fname" '.components.schemas[$s].properties[$f]["$ref"] // .components.schemas[$s].properties[$f].items["$ref"] // empty' "$SWAGGER_FILE" 2>/dev/null || true)
          if [ -n "$prop_ref" ] && [ "$prop_ref" != "" ]; then
            ref_name=$(echo "$prop_ref" | sed 's|#/components/schemas/||')
            ref_enum=$(jq -r --arg r "$ref_name" '
              def safe(v): (v // null);
              (
                safe(.components.schemas[$r].enum) //
                (.components.schemas[$r].allOf[]? | .enum) //
                (.components.schemas[$r].allOf[]? | .properties?[]? | .enum) //
                (.components.schemas[$r].properties?[]? | .enum) //
                null
              ) as $e |
              if $e == null then "" elif ($e | type) == "array" then ($e | join(",")) else "" end
            ' "$SWAGGER_FILE" 2>/dev/null || true)
            if [ -n "$ref_enum" ] && [ "$ref_enum" != "" ]; then
              fenum="$ref_enum"
              echo "[TRACE] تم استنتاج enum من schema المرجعي: $ref_name -> $fenum" >&2
            fi
          fi
        fi
      fi
    fi
  fi
  
  # إذا كانت metadata تطلب عرض كقائمة (select) أو أعطت خيارات، أنشئ SelectInput
  # Only treat as metadata-driven select when options is a non-empty array OR widget/widgetType is explicitly 'select'
  if { [ "$meta_options_count" -gt 0 ] ; } || [ "$meta_widget" = "select" ] || [ "$meta_widget_type" = "select" ]; then
    local enum_options=""
    # حاول استخراج عناصر من meta_options_raw (قد تكون JSON array)
    if [ -n "$meta_options_raw" ] && [ "$meta_options_raw" != "null" ]; then
      echo "$meta_options_raw" | jq -r '.[]' 2>/dev/null | while read -r enum_val; do
        enum_val=$(echo "$enum_val" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [ -n "$enum_val" ]; then
          enum_options="$enum_options
                      {
                        value: '$enum_val',
                        label: translations?.${SCREEN_NAME}?.[\`\${field.name}_\${enum_val}\`] || '$enum_val',
                      },"
        fi
      done
    fi

    cat << EOF
            {/* حقل ${fname} - قائمة منسدلة (من metadata) */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <SelectInput
                    id={field.name}
                    value={field.state.value}
                    onChange={(e) => field.handleChange(e.value)}
                    onBlur={field.handleBlur}
                    options={[${enum_options}
                    ]}
                    placeholder={translations?.${SCREEN_NAME}?.${fname} || '${meta_label:-اختر $fname}'}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${meta_label:-$fname}'}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    optionLabel="label"
                    optionValue="value"
                  />
                </div>
              )}
            </form.Field>
EOF
    return
  fi

  # تحديد إذا كان حقل Foreign Key
  local is_foreign_key=false
  if [ -n "$fk_endpoint" ] || [[ "$fname" == *"_Id" ]] || [[ "$fname" == *"_ID" ]] || [[ "$fname" == *"Id" && "$fname" != "Id" && "$fname" != "id" ]]; then
    is_foreign_key=true
    
    # استخراج اسم الجدول من اسم الحقل
    local table_name=$(echo "$fname" | sed 's/[_]Id$//' | sed 's/[_]ID$//' | sed 's/Id$//')
    local service_method="get${table_name}s"
    
    # إذا لم يكن هناك endpoint محدد، نستخدم اسم الجدول
    if [ -z "$fk_endpoint" ]; then
      fk_endpoint="/${table_name^^}"
    fi
    
    # تحديد حقل العرض المناسب بناءً على اسم الجدول
    local display_field=""
    case "${table_name^^}" in
      EMPLOYEE) display_field="EMPLOYEE_NAME" ;;
      DEPARTMENT) display_field="DEPARTMENT_NAME" ;;
      USER) display_field="USER_NAME" ;;
      CUSTOMER) display_field="CUSTOMER_NAME" ;;
      PRODUCT) display_field="PRODUCT_NAME" ;;
      *) display_field="NAME" ;; # الافتراضي
    esac
    
    cat << EOF
            {/* حقل ${fname} - مفتاح خارجي */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <ForeignKeyField
                    id={field.name}
                    value={field.state.value}
                    onChange={(value) => {
                      console.log('Foreign key changed:', value);
                      field.handleChange(value);
                    }}
                    onBlur={field.handleBlur}
                    service={() => ${LOWER_SCREEN}Service.${service_method}()}
                    placeholder={translations?.${SCREEN_NAME}?.${fname} || 'اختر ${fname}'}
                    displayField="${display_field}"
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                  />
                </div>
              )}
            </form.Field>
EOF
    return
  elif [ -n "$fenum" ] && [ "$fenum" != "empty" ] && [ "$fenum" != "null" ]; then
    # معالجة enum values
    local enum_options=""
    # إذا وجدت خيارات في metadata، استخدمها بدلاً من enum المستخرج
    if [ -n "$meta_options_raw" ] && [ "$meta_options_raw" != "null" ]; then
      # meta_options_raw قد تكون JSON array. حاول استخراج كل عنصر
      echo "$meta_options_raw" | jq -r '.[]' 2>/dev/null | while read -r enum_val; do
        enum_val=$(echo "$enum_val" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [ -n "$enum_val" ]; then
          enum_options="$enum_options
                      {
                        value: '$enum_val',
                        label: translations?.${SCREEN_NAME}?.[\`\${field.name}_\${enum_val}\`] || '$enum_val',
                      },"
        fi
      done
    else
      while IFS=, read -r enum_val; do
        enum_val=$(echo "$enum_val" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [ -n "$enum_val" ]; then
          enum_options="$enum_options
                      {
                        value: '$enum_val',
                        label: translations?.${SCREEN_NAME}?.[\`\${field.name}_\${enum_val}\`] || '$enum_val',
                      },"
        fi
      done <<< "$(echo "$fenum" | sed 's/[][]//g')"
    fi
    
    cat << EOF
            {/* حقل ${fname} - قائمة منسدلة */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <SelectInput
                    id={field.name}
                    value={field.state.value}
                    onChange={(e) => field.handleChange(e.value)}
                    onBlur={field.handleBlur}
                    options={[${enum_options}
                    ]}
                    placeholder={translations?.${SCREEN_NAME}?.${fname} || '${meta_label:-اختر $fname}'}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${meta_label:-$fname}'}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    optionLabel="label"
                    optionValue="value"
                  />
                </div>
              )}
            </form.Field>
EOF
    return
  else
    case "$ftype" in
      boolean)
        cat << EOF
            {/* حقل ${fname} - مفتاح تشغيل/إيقاف */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field flex items-center gap-3">
                  <InputSwitch
                    id={field.name}
                    checked={field.state.value || false}
                    onChange={(e) => {
                      console.log('Switch changed:', e.value);
                      field.handleChange(e.value);
                    }}
                    onBlur={field.handleBlur}
                  />
                  <label htmlFor={field.name} className="text-sm font-medium text-gray-700">
                    {translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                  </label>
                  {field.state.meta.errors.length > 0 && (
                    <small className="p-error block mt-1">{field.state.meta.errors.join(', ')}</small>
                  )}
                </div>
              )}
            </form.Field>
EOF
        ;;
      integer|number)
        cat << EOF
            {/* حقل ${fname} - رقم */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <NumberInput
                    id={field.name}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    value={field.state.value}
                    onChange={(e) => field.handleChange(e.value)}
                    onBlur={field.handleBlur}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    mode="decimal"
                    useGrouping={true}
                    minFractionDigits={0}
                    maxFractionDigits={2}
                    locale="ar-EG"
                  />
                </div>
              )}
            </form.Field>
EOF
        ;;
      string)
        if [ "$fformat" = "date" ]; then
          cat << EOF
            {/* حقل ${fname} - تاريخ */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <CalendarInput
                    id={field.name}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    value={field.state.value ? new Date(field.state.value) : null}
                    onChange={(e) => field.handleChange(e.value)}
                    onBlur={field.handleBlur}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    showIcon
                    dateFormat="dd/mm/yy"
                  />
                </div>
              )}
            </form.Field>
EOF
        elif [ "$fformat" = "date-time" ]; then
          cat << EOF
            {/* حقل ${fname} - تاريخ ووقت */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <CalendarInput
                    id={field.name}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    value={field.state.value ? new Date(field.state.value) : null}
                    onChange={(e) => field.handleChange(e.value)}
                    onBlur={field.handleBlur}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    showIcon
                    showTime
                    dateFormat="dd/mm/yy"
                  />
                </div>
              )}
            </form.Field>
EOF
        else
          # تحديد إذا كان حقل نص طويل
          local is_long_text=false
          if [[ "$fname" =~ [Dd]escription ]] || [[ "$fname" =~ [Nn]otes ]] || [[ "$fname" =~ [Cc]omments ]]; then
            is_long_text=true
          fi
          
          if [ "$is_long_text" = true ]; then
            cat << EOF
            {/* حقل ${fname} - نص طويل */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <TextareaInput
                    id={field.name}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    value={field.state.value || ''}
                    onChange={(e) => field.handleChange(e.target.value)}
                    onBlur={field.handleBlur}
                    rows={4}
                    autoResize
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    placeholder="أدخل ${fname}"
                  />
                </div>
              )}
            </form.Field>
EOF
          else
            cat << EOF
            {/* حقل ${fname} - نص */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <TextInput
                    id={field.name}
                    label={translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                    value={field.state.value || ''}
                    onChange={(e) => field.handleChange(e.target.value)}
                    onBlur={field.handleBlur}
                    error={serverErrors.${fname} || field.state.meta.errors.join(', ')}
                    className={classNames('w-full', { 'p-invalid': serverErrors.${fname} || field.state.meta.errors.length > 0 })}
                    placeholder="أدخل ${fname}"
                  />
                </div>
              )}
            </form.Field>
EOF
          fi
        fi
        ;;
      *)
        cat << EOF
            {/* حقل ${fname} - نص افتراضي */}
            <form.Field name="${fname}">
              {(field) => (
                <div className="field">
                  <label htmlFor={field.name} className="block text-sm font-medium text-gray-700 mb-2">
                    {translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                  </label>
                  <TextInput
                    id={field.name}
                    value={field.state.value || ''}
                    onChange={(e) => field.handleChange(e.target.value)}
                    onBlur={field.handleBlur}
                    className={classNames('w-full', { 'p-invalid': field.state.meta.errors.length > 0 })}
                    placeholder="أدخل ${fname}"
                  />
                  {field.state.meta.errors.length > 0 && (
                    <small className="p-error block mt-1">{field.state.meta.errors.join(', ')}</small>
                  )}
                </div>
              )}
            </form.Field>
EOF
        ;;
    esac
  fi
}
# =========================
# عدم إنشاء مكون ForeignKeyDropdown منفصل
# =========================
create_foreign_key_dropdown_component() {
  echo "✅ تم تعطيل إنشاء مكون ForeignKeyDropdown منفصل - سيتم استخدام مكون مدمج في الفورم"
  # لا نقوم بإنشاء أي مكون منفصل
}

# =========================
# شاشة Operation محسنة مع خدمات Foreign Keys وتنظيم الحقول
# =========================# =========================
# شاشة Operation محسنة مع خدمات Foreign Keys وتنظيم الحقول
# =========================
# =========================
# شاشة Operation محسنة مع خدمات Foreign Keys وتنظيم الحقول
# =========================
create_operation_screen(){
  echo "🚀 إنشاء شاشة Operation مع خدمات Foreign Keys وتنظيم الحقول..."
  safe_rm_dir "$OPERATION_DIR"
  mkdir -p "$OPERATION_DIR/components"
  
  # route.tsx
  cat > "$OPERATION_DIR/route.tsx" << EOF
import { Suspense, useMemo } from 'react'
import { useParams } from 'react-router'
import { GlobalLoader } from '@/components/tawr-globals'
import { globalsService, ${LOWER_SCREEN}Service } from '@/services'
import { Form } from './components/form'

export default function Page() {
  // التقاط المعامل من الرابط
  const { id } = useParams()

  // تحديد البيانات بناءً على وجود id
  const ${LOWER_SCREEN}Data = useMemo(() => {
    if (id) {
      // وضع التعديل - جلب بيانات السجل
      return ${LOWER_SCREEN}Service.getOne(id)
    }
    // وضع الإضافة - إرجاع قيم افتراضية فارغة
    return Promise.resolve({})
  }, [id])

  // ترجمة النصوص
  const translations = useMemo(() => globalsService.translations(), [])

  return (
    <Suspense fallback={<GlobalLoader />}>
      <Form resources={{ ${LOWER_SCREEN}Data, translations }} />
    </Suspense>
  )
}
EOF
  
  # components/form.tsx - مع دعم خدمات Foreign Keys وتنظيم الحقول
  local SCHEMA_NAME=""
  local FIELDS=""
  
  # محاولة الحصول على schema من swagger
  if [ -f "$SWAGGER_FILE" ] && has_schemas; then 
    SCHEMA_NAME="$(best_data_schema_name)"
    if [ -n "$SCHEMA_NAME" ]; then
      echo "[DEBUG] اسم الـ schema المختار (operation): $SCREEN_NAME"
      FIELDS="$(generate_schema_fields_with_fk || echo "")"
      echo "[DEBUG] الحقول المستخرجة مع FK (operation):"
      echo "$FIELDS"
    else
      echo "[WARNING] لم يتم العثور على schema مناسب في swagger.json (operation) - سيتم إنشاء حقول افتراضية"
    fi
  else
    echo "[WARNING] ملف swagger غير موجود أو لا يحتوي على schemas (operation) - سيتم إنشاء حقول افتراضية"
  fi

  # إنشاء مكونات منفصلة لحقول الملفات أولاً
  if [ -n "$FIELDS" ]; then
    echo "$FIELDS" | while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
      # تجاهل حقل ID
      if [[ "$fname" =~ ^[Ii]d$ ]]; then
        continue
      fi
      
      # إذا كان حقل ملف، أنشئ مكون منفصل
      if [ "${is_file}" = "true" ]; then
        echo "[DEBUG] إنشاء مكون منفصل لحقل الملف: $fname" >&2
        create_file_field_component "$fname" ""
      fi
    done
  fi

  # إنشاء ملف form.tsx مع دعم خدمات Foreign Keys وتنظيم الحقول
cat > "$OPERATION_DIR/components/form.tsx" << EOF
import { useForm } from '@tanstack/react-form'
import { Button } from 'primereact/button'
import { SelectInput, TextInput, TextareaInput, CalendarInput, NumberInput, FileInput } from '@reactive/ui'
import { use, useMemo, useState, useEffect } from 'react'
import { classNames } from 'primereact/utils'
import { ${LOWER_SCREEN}Service } from '@/services'

// استيراد مكونات حقول الملفات المنفصلة
EOF

# إضافة استيرادات لحقول الملفات - استخدم فقط is_file=true
if [ -n "$FIELDS" ]; then
  echo "$FIELDS" | while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
    if [ "${is_file}" = "true" ]; then
      echo "import { ${fname} } from './${fname}'" >> "$OPERATION_DIR/components/form.tsx"
    fi
  done
fi

# متابعة باقي ملف form.tsx
cat >> "$OPERATION_DIR/components/form.tsx" << EOF

// ---------------------------
// Generated field metadata (injected by create_screen.sh if available)
// ---------------------------
const GENERATED_FIELD_METADATA = ${METADATA_JSON:-{}};

// دالة مساعدة لتحديد إذا كان الحقل يجب أن يظهر
const shouldShowField = (fieldName: string, formValues: any) => {
  const fieldMetadata = GENERATED_FIELD_METADATA[fieldName];
  if (!fieldMetadata) return true;
  
  // التحقق من خاصية visible
  if (fieldMetadata.visible === false) return false;
  
  // التحقق من القواعد الشرطية
  const rules = fieldMetadata.rules;
  if (!rules || rules.length === 0) return true;
  
  return rules.every(rule => {
    const fieldValue = formValues[rule.field];
    switch (rule.op) {
      case '==': return fieldValue == rule.value;
      case '===': return fieldValue === rule.value;
      case '!=': return fieldValue != rule.value;
      default: return true;
    }
  });
};

export function Form({
  resources,
}: {
  resources: { ${LOWER_SCREEN}Data: Promise<any>; translations: Promise<any> }
}) {
  // get resource data
  const defaultValues = use(resources.${LOWER_SCREEN}Data)
  const translations = use(resources.translations)

  // Field metadata defaults and required list
  const FIELD_DEFAULTS = useMemo(() => {
    const d: Record<string, any> = {};
    Object.keys(GENERATED_FIELD_METADATA || {}).forEach((k) => {
      if (GENERATED_FIELD_METADATA[k] && GENERATED_FIELD_METADATA[k].defaultValue !== undefined) {
        d[k] = GENERATED_FIELD_METADATA[k].defaultValue;
      }
    });
    return d;
  }, []);

  const mergedDefaults = useMemo(() => ({ ...(defaultValues || {}), ...FIELD_DEFAULTS }), [defaultValues, FIELD_DEFAULTS]);

  const REQUIRED_FIELDS = Object.keys(GENERATED_FIELD_METADATA || {}).filter(k => GENERATED_FIELD_METADATA[k] && GENERATED_FIELD_METADATA[k].required);

  // Shared server-side validation errors
  const [serverErrors, setServerErrors] = useState<Record<string, string>>({})

  // create form
  const form = useForm({
    defaultValues: mergedDefaults,
    onSubmit: async ({ value }) => {
      // client-side required validation based on metadata
      const missing = REQUIRED_FIELDS.filter(k => value[k] === null || value[k] === undefined || value[k] === '');
      if (missing.length > 0) {
        const errs: Record<string, string> = {};
        missing.forEach(m => { errs[m] = 'هذا الحقل مطلوب'; });
        setServerErrors(errs);
        return;
      }
      try {
        // تنظيف البيانات - إزالة الحقول الفارغة
        const cleanedValue = Object.fromEntries(
          Object.entries(value).filter(([_, v]) => v !== null && v !== undefined && v !== '')
        )
        
        // مسح أخطاء الخادم السابقة
        setServerErrors({})

        if (defaultValues.id) {
          await ${LOWER_SCREEN}Service.update(defaultValues.id, cleanedValue)
        } else {
          await ${LOWER_SCREEN}Service.add(cleanedValue)
        }
      } catch (error: any) {
        console.log('Error saving form:', error)

        if (error && error.status === 400 && error.errors) {
          const fieldErrors: Record<string, string> = {}
          Object.entries(error.errors).forEach(([field, messages]) => {
            if (Array.isArray(messages) && messages.length > 0) {
              fieldErrors[field] = messages.join(', ')
            }
          })

          if (Object.keys(fieldErrors).length > 0) {
            setServerErrors(fieldErrors)
            return
          }
        }

        console.error('Error saving form:', error)
        throw error
      }
    },
  })

  const goBack = () => {
    window.history.back()
  }

  return (
    <div className="h-full overflow-y-auto px-4 md:px-16 py-4">
      <div className="flex flex-col md:flex-row md:items-center md:justify-between mb-4">
        <div className="mb-6">
          <h1 className="text-2xl font-bold text-gray-900 mb-2">
            {translations?.GENERAL?.${SCREEN_NAME} || '${SCREEN_NAME}'}
          </h1>
          <p className="text-gray-600">
            {defaultValues.id ? 'تعديل البيانات' : 'إضافة جديد'}
          </p>
        </div>

        {/* Form Actions */}
        <div className="flex justify-end gap-4">
          <button
            type="button"
            onClick={() => { form.reset(); setServerErrors({}) }}
            className="px-4 py-2 text-gray-700 bg-gray-100 border border-gray-300 rounded-md hover:bg-gray-200 focus:outline-none focus:ring-2 focus:ring-gray-500"
          >
            إعادة تعيين
          </button>
          
          <button
            type="button"
            onClick={() => goBack()}
            className="px-4 py-2 text-gray-700 bg-gray-100 border border-gray-300 rounded-md hover:bg-gray-200 focus:outline-none focus:ring-2 focus:ring-gray-500"
          >
            الرجوع
          </button>
          
          <form.Subscribe
            selector={(state) => [
              state.isSubmitting,
              !state.isDirty || state.isSubmitting || !state.isValid,
            ]}
          >
            {([isSubmitting, isDisabled]) => (
              <Button
                disabled={isDisabled}
                type="button"
                loading={isSubmitting}
                className="gap-2"
                onClick={() => form.handleSubmit()}
              >
                {defaultValues.id ? 'حفظ التغييرات' : 'حفظ الجديد'}
              </Button>
            )}
          </form.Subscribe>
        </div>
      </div>

      <form
        onSubmit={(e) => {
          e.preventDefault()
          e.stopPropagation()
          form.handleSubmit()
        }}
        className="space-y-6"
      >
        <div className="overflow-auto">
          <div className="space-y-8">
            {/* Main Form Layout */}
            <div className="bg-white p-6 rounded-lg shadow-sm border">
              <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-6">
EOF

# إضافة الحقول بناءً على الميتاداتا
if [ -n "$FIELDS" ]; then
  echo "$FIELDS" | while IFS=: read -r fname ftype fformat fenum fk_endpoint is_file; do
    # تجاهل حقل ID
    if [[ "$fname" =~ ^[Ii]d$ ]]; then
      continue
    fi
    
    # الحصول على ميتاداتا الحقل
    local field_metadata="GENERATED_FIELD_METADATA.${fname}"
    
    # التحقق من إذا كان الحقل مرئي افتراضيًا
    local visible=true
    if [ -n "$METADATA_JSON" ]; then
      visible=$(echo "$METADATA_JSON" | grep -A 10 "\"$fname\"" | grep -q "\"visible\": false" && echo "false" || echo "true")
    fi
    
    if [ "$visible" = "false" ]; then
      continue
    fi
    
    # إذا كان حقل ملف، استخدم المكون المنفصل
    if [ "${is_file}" = "true" ]; then
      cat >> "$OPERATION_DIR/components/form.tsx" << EOF
                <form.Field name="$fname">
                  {(field) => (
                    <form.Subscribe selector={(state) => [state.values]}>
                      {([formValues]) => {
                        const shouldShow = shouldShowField("$fname", formValues);
                        if (!shouldShow) return null;
                        
                        return (
                          <${fname}
                            field={field}
                            translations={translations}
                            className={classNames('w-full', { 'p-invalid': field.state.meta.errors.length > 0 })}
                          />
                        );
                      }}
                    </form.Subscribe>
                  )}
                </form.Field>
EOF
    # إذا كان حقل select، نستخدم SelectInput
    elif [ -n "$fenum" ] || [ -n "$fk_endpoint" ]; then
      cat >> "$OPERATION_DIR/components/form.tsx" << EOF
                <form.Field name="$fname">
                  {(field) => (
                    <form.Subscribe selector={(state) => [state.values]}>
                      {([formValues]) => {
                        const shouldShow = shouldShowField("$fname", formValues);
                        if (!shouldShow) return null;
                        
                        return (
                          <div className="field">
                            <label htmlFor={field.name} className="block text-sm font-medium text-gray-700 mb-2">
                              {translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                            </label>
                            <SelectInput
                              id={field.name}
                              value={field.state.value}
                              onChange={(e) => field.handleChange(e.value)}
                              onBlur={field.handleBlur}
                              options={
                                GENERATED_FIELD_METADATA.${fname}?.options?.map((opt: any) => ({ 
                                  label: opt, 
                                  value: opt 
                                })) || []
                              }
                              className={classNames('w-full', { 'p-invalid': field.state.meta.errors.length > 0 })}
                              placeholder="اختر ${fname}"
                              showClear
                            />
                            {field.state.meta.errors.length > 0 && (
                              <small className="p-error block mt-1">{field.state.meta.errors.join(', ')}</small>
                            )}
                          </div>
                        );
                      }}
                    </form.Subscribe>
                  )}
                </form.Field>
EOF
    # إذا كان حقل نصي عادي
    else
      cat >> "$OPERATION_DIR/components/form.tsx" << EOF
                <form.Field name="$fname">
                  {(field) => (
                    <form.Subscribe selector={(state) => [state.values]}>
                      {([formValues]) => {
                        const shouldShow = shouldShowField("$fname", formValues);
                        if (!shouldShow) return null;
                        
                        return (
                          <div className="field">
                            <label htmlFor={field.name} className="block text-sm font-medium text-gray-700 mb-2">
                              {translations?.${SCREEN_NAME}?.${fname} || '${fname}'}
                            </label>
                            <TextInput
                              id={field.name}
                              value={field.state.value || ''}
                              onChange={(e) => field.handleChange(e.target.value)}
                              onBlur={field.handleBlur}
                              className={classNames('w-full', { 'p-invalid': field.state.meta.errors.length > 0 })}
                              placeholder="أدخل ${fname}"
                            />
                            {field.state.meta.errors.length > 0 && (
                              <small className="p-error block mt-1">{field.state.meta.errors.join(', ')}</small>
                            )}
                          </div>
                        );
                      }}
                    </form.Subscribe>
                  )}
                </form.Field>
EOF
    fi
  done
else
  # حقول افتراضية
  cat >> "$OPERATION_DIR/components/form.tsx" << 'EOF'
            {/* الحقول الافتراضية */}
            <form.Field name="name">
              {(field) => (
                <div className="field">
                  <label htmlFor={field.name} className="block text-sm font-medium text-gray-700 mb-2">
                    الاسم
                  </label>
                  <TextInput
                    id={field.name}
                    value={field.state.value || ''}
                    onChange={(e) => field.handleChange(e.target.value)}
                    onBlur={field.handleBlur}
                    className={classNames('w-full', { 'p-invalid': field.state.meta.errors.length > 0 })}
                    placeholder="أدخل الاسم"
                  />
                  {field.state.meta.errors.length > 0 && (
                    <small className="p-error block mt-1">{field.state.meta.errors.join(', ')}</small>
                  )}
                </div>
              )}
            </form.Field>
EOF
fi

cat >> "$OPERATION_DIR/components/form.tsx" << EOF
              </div>
            </div>
          </div>
        </div>
      </form>
    </div>
  )
}
EOF

echo "✅ Operation: $OPERATION_DIR (مع استخدام فعّال للميتا داتا ومكونات @reactive/ui)"
}
# =========================
# شاشة Index (قائمة بسيطة) - مصححة لقراءة الأعمدة من Swagger
# =========================
create_index_route() {
    echo "📋 إنشاء شاشة Index (قائمة بسيطة)..."
    safe_rm_dir "$INDEX_DIR"
    mkdir -p "$INDEX_DIR"
    
    # استخراج الأعمدة من Swagger
    local COLUMNS_DEFINITION=""
    local SCHEMA_NAME=""
    local FIELDS=""
    
    # محاولة الحصول على schema من swagger
    if [ -f "$SWAGGER_FILE" ] && has_schemas; then 
        SCHEMA_NAME="$(best_data_schema_name)"
        if [ -n "$SCHEMA_NAME" ]; then
            echo "[DEBUG] اسم الـ schema المختار (index): $SCREEN_NAME"
            FIELDS="$(generate_schema_fields_with_fk || echo "")"
            echo "[DEBUG] الحقول المستخرجة (index):"
            echo "$FIELDS"
            
            # إنشاء تعريف الأعمدة من الحقول
            if [ -n "$FIELDS" ]; then
                COLUMNS_DEFINITION=$(
                    echo "$FIELDS" | while IFS=: read -r line; do
                        fname=$(echo "$line" | cut -d: -f1)
                        ftype=$(echo "$line" | cut -d: -f2)
                        fenum=$(echo "$line" | cut -d: -f4)
                        
                        # تجاهل بعض الحقول النظامية
                        if [[ "$fname" =~ ^(id|Id|ID)$ ]] || 
                           [[ "$fname" =~ ^(created|updated|modified) ]] || 
                           [[ "$fname" =~ ^(Created|Updated|Modified) ]]; then
                            continue
                        fi
                        
                        # إنشاء تعريف العمود
                        cat << COLUMN
    { 
      field: '${fname}', 
      header: '${fname}', 
      visible: true,
      body: (rowData: ${SCREEN_NAME}Item) => rowData?.${fname} || '-',
      sortable: true,
      filter: true,
      filterPlaceholder: "البحث بـ ${fname}"
    },
COLUMN
                    done
                )
            fi
        fi
    fi
    
    # إذا لم نتمكن من استخراج الأعمدة من Swagger، استخدم الأعمدة الافتراضية
    if [ -z "$COLUMNS_DEFINITION" ]; then
        COLUMNS_DEFINITION='
    { 
      field: "Name", 
      header: "الاسم", 
      visible: true,
      body: nameBodyTemplate,
      sortable: true,
      filter: true,
      filterPlaceholder: "البحث بالاسم"
    },
    { 
      field: "STATUS", 
      header: "الحالة", 
      visible: true,
      body: statusBodyTemplate,
      sortable: true,
      filter: true,
      filterPlaceholder: "البحث بالحالة"
    },
    { 
      field: "CREATED_AT", 
      header: "تاريخ الإنشاء", 
      visible: false,
      body: (rowData: ${SCREEN_NAME}Item) => dateBodyTemplate(rowData.CREATED_AT || ""),
      sortable: true,
      filter: true,
      dataType: "date"
    },'
    fi

    # إنشاء ملف route.tsx
  cat > "$INDEX_DIR/route.tsx" << EOF
  import React, { useState, useMemo, useEffect, Suspense } from 'react';
  import { use } from 'react';
import { AdvancedDataTable, AdvancedFiltersDialog } from '@/components/common/ja_components';
import { ${SCREEN_NAME}Service, globalsService } from '@/services';
import { GlobalLoader } from '@/components/tawr-globals';

import { Dialog } from 'primereact/dialog';
import { useNavigate } from 'react-router';
import { Tag } from 'primereact/tag';
import { Button } from 'primereact/button';
import { Badge } from 'primereact/badge';
import { Message } from 'primereact/message';
import { Card } from 'primereact/card';
import { Avatar } from 'primereact/avatar';
import { Chip } from 'primereact/chip';
import { Accordion, AccordionTab } from 'primereact/accordion';
import { Checkbox } from 'primereact/checkbox';
import { ProgressSpinner } from 'primereact/progressspinner';
import { InputTextarea } from 'primereact/inputtextarea';
import "./styles.css";
import { classNames } from 'primereact/utils';

// تحديث واجهة FilterField لتتوافق مع الواجهة الجديدة مع دعم المفاتيح الخارجية
interface FilterField {
  field: string;
  label: string;
  type: 'text' | 'number' | 'date' | 'boolean' | 'select' | 'multiselect' | 'foreign';
  operator?: 'and' | 'or';
  constraints: Array<{
    value: any;
    matchMode: string;
  }>;
  options?: Array<{ label: string; value: any }>;
  // خصائص جديدة للمفاتيح الخارجية
  foreignKey?: {
    displayField: string; // الحقل الذي سيتم عرضه في القائمة
    valueField: string;  // الحقل الذي يمثل القيمة
    endpoint?: string;   // نقطة النهاية لجلب البيانات (اختياري)
    data?: any[];        // البيانات مباشرة (اختياري)
    // خاصية جديدة للتحكم في كيفية إرسال البيانات
    sendAs?: 'value' | 'object' | 'custom'; // إرسال القيمة فقط أو الكائن كاملاً أو حقل مخصص
    sendField?: string;   // الحقل الذي سيتم إرساله (إذا كان sendAs هو 'custom')
  };
}

// تعريف الـ interfaces بناءً على Swagger
interface ${SCREEN_NAME}Item {
  Id?: string;
  ID?: string;
  id?: string;
EOF

    # إضافة الحقول إلى الـ interface
    if [ -n "$FIELDS" ]; then
        echo "$FIELDS" | while IFS=: read -r line; do
            fname=$(echo "$line" | cut -d: -f1)
            ftype=$(echo "$line" | cut -d: -f2)
            
      # تحويل نوع Swagger إلى TypeScript
      case "$ftype" in
        integer|number) ts_type="number" ;;
        boolean) ts_type="boolean" ;;
        *) ts_type="string" ;;
      esac

      # تجاهل حقل ID الأساسي
      if [[ ! "$fname" =~ ^(id|Id|ID)$ ]]; then
        # التحقق من وجود خيارات في metadata لتحويل النوع إلى union
        meta_opts=$(metadata_get "$fname" "options" 2>/dev/null || true)
        if [ -n "$meta_opts" ] && [ "$meta_opts" != "null" ]; then
          union_vals=$(echo "$meta_opts" | jq -r '.[]' 2>/dev/null | sed -e 's/^/"/' -e 's/$/"/' | tr '\n' '|' | sed 's/|$//')
          if [ -n "$union_vals" ]; then
            echo "  ${fname}?: $union_vals;" >> "$INDEX_DIR/route.tsx"
          else
            echo "  ${fname}?: ${ts_type};" >> "$INDEX_DIR/route.tsx"
          fi
        else
          echo "  ${fname}?: ${ts_type};" >> "$INDEX_DIR/route.tsx"
        fi
      fi
        done
    else
        # الحقول الافتراضية
        cat >> "$INDEX_DIR/route.tsx" << EOF
  Name?: string;
  STATUS?: string;
  CREATED_AT?: string;
  // أضف الحقول الأخرى حسب الحاجة
EOF
    fi

    cat >> "$INDEX_DIR/route.tsx" << EOF
}

export default function Page() {
  const { isDisabled: isCreateDisabled } = { isDisabled: false };
  const { isDisabled: isEditDisabled } = { isDisabled: false };
  const { isDisabled: isDeleteDisabled } = { isDisabled: false };
  const { isDisabled: isViewDisabled } = { isDisabled: false };
  
  const [selectedRows, setSelectedRows] = useState<${SCREEN_NAME}Item[]>([]);
  const [showAdvancedFilters, setShowAdvancedFilters] = useState(false);
  const [search, setSearch] = useState('');
  const [pageIndex, setPageIndex] = useState(0);
  const [pageSize, setPageSize] = useState(10);
  const [filters, setFilters] = useState<any>({});
  const [activeFiltersCount, setActiveFiltersCount] = useState(0);

  // الموارد (Promises) — نستخدم use + Suspense لقراءة البيانات بشكل متزامن وآمن
  const translationsPromise = useMemo(() => globalsService.translations(), []);
  const dataPromise = useMemo(() => {
    // stringify filters to use in deps
    return ${SCREEN_NAME}Service.getAll({ page: pageIndex + 1, size: pageSize, search, ...filters });
  }, [search, pageIndex, pageSize, JSON.stringify(filters)]);

  const translation = use(translationsPromise);
  const result = use(dataPromise);
  const data = result?.ITEMS || [];
  const totalRecords = result?.PAGE_INFO?.TotalItems || 0;
  
  const navigate = useNavigate();

  // Suspense/Use-based data loading replaces useEffect fetches
  // المترجمين والبيانات يتم تحميلهم عبر Promises ومستهلكين باستخدام use() داخل Suspense

  // حساب عدد الفلاتر النشطة
  useEffect(() => {
    let count = 0;
    Object.keys(filters).forEach(field => {
      const filter = filters[field];
      if (filter && filter.constraints) {
        filter.constraints.forEach((constraint: any) => {
          if (constraint.value !== null && constraint.value !== undefined && constraint.value !== '') {
            count++;
          }
        });
      }
    });
    setActiveFiltersCount(count);
  }, [filters]);

  const key = 'Id';

  const onGlobalFilterChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const value = e.target.value;
    setSearch(value);
    setPageIndex(0);
  };

  const onPage = (event: any) => {
    setPageIndex(event.page);
    setPageSize(event.rows);
  };

  const updateFilters = (newFilters: any) => {
    console.log("Updating filters:", newFilters);
    setFilters(prev => ({
      ...prev,
      ...newFilters
    }));
    setPageIndex(0);
  };

  const handleDelete = async (rowData: ${SCREEN_NAME}Item) => {
    const itemId = rowData.Id || rowData.ID || rowData.id;
    if (!itemId) return;
    
    if (!confirm(translation?.MESSAGES?.CONFIRM_DELETE || 'هل أنت متأكد من حذف هذا العنصر؟')) return;
    
    try {
      await ${SCREEN_NAME}Service.delete(itemId);
      fetchData();
    } catch (error) {
      console.error('Error in handleDelete:', error);
      alert(translation?.MESSAGES?.DELETE_ERROR || 'حدث خطأ أثناء الحذف');
    }
  };

  const handleBulkDelete = async () => {
    if (selectedRows.length === 0) return;
    
    if (!confirm((translation?.MESSAGES?.CONFIRM_BULK_DELETE || 'هل أنت متأكد من حذف {count} عنصر؟').replace('{count}', selectedRows.length.toString()))) return;
    
    try {
      await Promise.all(selectedRows.map(item => {
        const itemId = item.Id || item.ID || item.id;
        return itemId ? ${SCREEN_NAME}Service.delete(itemId) : Promise.resolve();
      }));
      setSelectedRows([]);
      fetchData();
    } catch (error) {
      console.error('Error in handleBulkDelete:', error);
      alert(translation?.MESSAGES?.BULK_DELETE_ERROR || 'حدث خطأ أثناء الحذف');
    }
  };

  // مسح جميع الفلاتر
  const clearAllFilters = () => {
    if (activeFiltersCount > 0) {
      if (confirm(translation?.MESSAGES?.CONFIRM_CLEAR_FILTERS || 'هل أنت متأكد من مسح جميع الفلاتر؟')) {
        setFilters({});
        setSearch('');
        setPageIndex(0);
      }
    }
  };

  // قوالب عرض البيانات
  const nameBodyTemplate = (rowData: ${SCREEN_NAME}Item) => {
    return rowData?.Name || rowData?.name || '-';
  };

  const statusBodyTemplate = (rowData: ${SCREEN_NAME}Item) => {
    const status = rowData?.STATUS || rowData?.status || 'ACTIVE';
    const getStatusConfig = (status: string) => {
      switch (status?.toUpperCase()) {
        case 'ACTIVE': return { severity: 'success', label: 'نشط' };
        case 'INACTIVE': return { severity: 'warning', label: 'غير نشط' };
        default: return { severity: 'secondary', label: status || 'غير محدد' };
      }
    };
    const config = getStatusConfig(status);
    return <Tag severity={config.severity} value={config.label} />;
  };

  const dateBodyTemplate = (dateString: string) => {
    if (!dateString) return '-';
    try {
      return new Date(dateString).toLocaleDateString('ar-SA');
    } catch {
      return dateString;
    }
  };

  const actionsBodyTemplate = (rowData: ${SCREEN_NAME}Item) => {
    const itemId = rowData.Id || rowData.ID || rowData.id;
    if (!itemId) return null;
    
    return (
      <div className="flex gap-1">
        <Button
          icon="pi pi-eye"
          className="p-button-sm p-button-success"
          tooltip="عرض"
          tooltipOptions={{ position: 'top' }}
          onClick={() => navigate(\`view/\${itemId}\`)}
        />
        <Button
          icon="pi pi-pencil"
          className="p-button-sm p-button-warning"
          tooltip="تعديل"
          tooltipOptions={{ position: 'top' }}
          onClick={() => navigate(\`edit/\${itemId}\`)}
        />
        <Button
          icon="pi pi-trash"
          className="p-button-sm p-button-danger"
          tooltip="حذف"
          tooltipOptions={{ position: 'top' }}
          onClick={() => handleDelete(rowData)}
        />
      </div>
    );
  };

  // تعريف الأعمدة - مولد تلقائياً من Swagger
  const columns = [
    ${COLUMNS_DEFINITION}
    { 
      field: 'actions', 
      header: 'الإجراءات', 
      visible: true,
      body: actionsBodyTemplate,
      sortable: false
    }
  ];

  // تعريف الفلاتر المتقدمة بناءً على الحقول
  const advancedFilters: FilterField[] = [
    { 
      field: 'Name', 
      label: 'الاسم', 
      type: 'text',
      operator: 'and',
      constraints: [{ value: null, matchMode: 'contains' }]
    },
    { 
      field: 'STATUS', 
      label: 'الحالة', 
      type: 'select',
      operator: 'and',
      constraints: [{ value: null, matchMode: 'equals' }],
      options: [
        { label: 'نشط', value: 'ACTIVE' },
        { label: 'غير نشط', value: 'INACTIVE' }
      ]
    }
  ];

  // الحقول المتاحة للفلاتر المخصصة
  const availableFields = [
    { 
      label: 'الاسم', 
      value: 'Name', 
      type: 'text'
    },
    { 
      label: 'الحالة', 
      value: 'STATUS', 
      type: 'select', 
      options: [
        { label: 'نشط', value: 'ACTIVE' },
        { label: 'غير نشط', value: 'INACTIVE' }
      ]
    },
    { 
      label: 'تاريخ الإنشاء', 
      value: 'CREATED_AT', 
      type: 'date' 
    }
  ];

  return (
    <Suspense fallback={<GlobalLoader />}>
      <div className="h-full flex flex-col">
      <div className="flex-grow">
        <div className="min-h-full">
          {/* شريط الأدوات مع زر الفلاتر المتقدمة */}
          <div className="flex justify-between items-center p-2 bg-gray-50 border-b">
            <div className="flex items-center gap-4">
              <h2 className="text-xl font-bold">{translation?.GENERAL?.${SCREEN_NAME}_MANAGEMENT || 'إدارة ${SCREEN_NAME}'}</h2>
              
              {/* عرض عدد الفلاتر النشطة */}
              {activeFiltersCount > 0 && (
                <div className="flex items-center gap-2">
                  <Badge 
                    value={activeFiltersCount} 
                    severity="warning" 
                    className="text-sm"
                  />
                  <span className="text-sm text-gray-600">
                    {activeFiltersCount === 1 
                      ? translation?.GENERAL?.ACTIVE_FILTERS || 'فلتر نشط'
                      : (translation?.GENERAL?.ACTIVE_FILTERS_COUNT || '{count} فلاتر نشطة').replace('{count}', activeFiltersCount.toString())
                    }
                  </span>
                </div>
              )}
            </div>
          </div>
          
          <AdvancedDataTable
            data={data}
            columns={columns}
            loading={false}
            totalRecords={totalRecords}
            first={pageIndex * pageSize}
            rows={pageSize}
            onPage={onPage}
            filters={filters}
            performanceOptions={{
              virtualScroll: true,
              lazy: true,
              scrollHeight: "calc(100vh - 300px)",
              rowHeight: 56,
              loadingDelay: 300
            }}
            onFilter={(e) => {
              console.log("Table filters changed:", e.filters);
              setFilters(e.filters);
            }}
            actionsLayout={{
              primaryActionsPosition: 'header-left',
              secondaryActionsPosition: 'header-right'
            }}
            globalFilter={search}
            globalFilterFields={columns.filter(col => col.visible).map(col => col.field as string)}
            selection={selectedRows}
            onSelectionChange={(e) => setSelectedRows(e.value)}
            header={null}
            emptyMessage={translation?.GENERAL?.NO_DATA || "لا توجد بيانات للعرض."}
            scrollable
            scrollHeight="flex"
            resizableColumns
            columnResizeMode="expand"
            stripedRows
            selectionMode="multiple"
            paginator
            rowsPerPageOptions={[5, 10, 25, 50]}
            dataKey="Id"
            columnConfig={{
              defaultVisible: columns.filter(col => col.visible).map(col => col.field as string),
              hideable: true,
              reorderable: true,
              resizable: true,
            }}
            advancedFilters={{
              label: "فلاتر متقدمة",
              visible: showAdvancedFilters,
              setVisible: setShowAdvancedFilters,
              filters: advancedFilters,
              onApplyFilters: (filterValues) => {
                console.log("Applied filters:", filterValues);
                
                const formattedFilters: any = {};
                
                Object.keys(filterValues).forEach(field => {
                  const filter = filterValues[field];
                  formattedFilters[field] = {
                    operator: filter.operator,
                    constraints: filter.constraints
                  };
                });
                
                console.log("Formatted filters:", formattedFilters);
                setFilters(formattedFilters);
                setPageIndex(0);
                setShowAdvancedFilters(false);
                
                if (translation?.MESSAGES?.FILTERS_APPLIED) {
                  console.log(translation.MESSAGES.FILTERS_APPLIED);
                }
              },
              onClearFilters: () => {
                console.log("Clearing filters");
                setFilters({});
                setPageIndex(0);
                setShowAdvancedFilters(false);
              }
            }}
            
            actions={{
              create: {
                label: translation?.GENERAL?.Add || 'إضافة جديد',
                icon: 'pi pi-plus',
                command: () => navigate('create'),
                disabled: isCreateDisabled,
              },
              view: {
                label: translation?.GENERAL?.VIEW || 'عرض',
                icon: 'pi pi-eye',
                command: (data) => {
                  const itemId = data.Id || data.ID || data.id;
                  if (itemId) navigate(\`view/\${itemId}\`);
                },
                disabled: isViewDisabled,
              },
              edit: {
                label: translation?.GENERAL?.EDIT || 'تعديل',
                icon: 'pi pi-pencil',
                command: (data) => {
                  const itemId = data.Id || data.ID || data.id;
                  if (itemId) navigate(\`edit/\${itemId}\`);
                },
                disabled: isEditDisabled,
              },
              delete: {
                label: translation?.GENERAL?.Delete || 'حذف',
                icon: 'pi pi-trash',
                command: handleDelete,
                disabled: isDeleteDisabled,
              },
            }}
            exportOptions={{
              csv: true,
              excel: true,
              pdf: true,
              onExport: (format) => {
                console.log(\`Exporting to \${format}\`);
              },
            }}
            searchConfig={{
              visible: true,
              placeholder: translation?.GENERAL?.SEARCH || 'البحث...',
              fields: columns.filter(col => col.visible).map(col => col.field as string),
              onSearch: (query) => setSearch(query),
            }}
            translation={translation?.GENERAL || {}}
            displayConfig={{
              showActionsAsMenu: true,
              actionsMenuPosition: 'right',
              editOnFirstColumn: true,
            }}
          />
        </div>
      </div>
      
      {/* دايلوج الفلاتر المتقدمة */}
      <AdvancedFiltersDialog
        visible={showAdvancedFilters}
        onHide={() => setShowAdvancedFilters(false)}
        filters={advancedFilters}
        availableFields={availableFields}
        showAddFilterButton={true}
        enableQuickFilters={true}
        enableSavedFilters={true}
        enableFilterPresets={true}
        savedFilters={[]}
        onSaveFilter={() => {}}
        onLoadFilter={() => {}}
        onDeleteFilter={() => {}}
        layout="tabs"
        enableFilterGroups={true}
        enableFilterLogic={true}
        enableDateRange={true}
        enableNumberRange={true}
        enableAdvancedSearch={true}
        enableFilterChips={true}
        onApply={(filterValues) => {
          console.log("Applied filters:", filterValues);
          
          const formattedFilters: any = {};
          
          Object.keys(filterValues).forEach(field => {
            const filter = filterValues[field];
            formattedFilters[field] = {
              operator: filter.operator,
              constraints: filter.constraints
            };
          });
          
          console.log("Formatted filters:", formattedFilters);
          setFilters(formattedFilters);
          setPageIndex(0);
          setShowAdvancedFilters(false);
          
          if (translation?.MESSAGES?.FILTERS_APPLIED) {
            console.log(translation.MESSAGES.FILTERS_APPLIED);
          }
        }}
        onClear={() => {
          console.log("Clearing filters");
          setFilters({});
          setPageIndex(0);
          setShowAdvancedFilters(false);
        }}
        translation={translation?.FILTERS || {}}
        header={translation?.GENERAL?.ADVANCED_FILTERS || "فلاتر متقدمة"}
        width="70vw"
        showOperators={true}
        showMatchModes={true}
        defaultMatchMode="contains"
        defaultOperator="and"
        applyButtonLabel={translation?.FILTERS?.APPLY || "تطبيق"}
        clearButtonLabel={translation?.FILTERS?.CLEAR || "مسح"}
        cancelButtonLabel={translation?.FILTERS?.CANCEL || "إلغاء"}
      />
    </div>
    </Suspense>
  );
}
EOF

    # استبدال المتغيرات
    sed -i "s/SCREEN_NAME/$SCREEN_NAME/g" "$INDEX_DIR/route.tsx"
    
    # إنشاء ملف CSS
    cat > "$INDEX_DIR/styles.css" << EOF
/* أنماط CSS مخصصة لشاشة $SCREEN_NAME */
.p-datatable-wrapper {
  font-family: 'Tajawal', sans-serif;
}

.p-datatable .p-datatable-tbody > tr > td {
  padding: 1rem 1rem;
}

.p-datatable .p-datatable-thead > tr > th {
  background-color: #f8f9fa;
  color: #495057;
  font-weight: 600;
}

.p-button {
  margin-right: 0.5rem;
}

.p-tag {
  font-size: 0.75rem;
}

.p-badge {
  font-size: 0.75rem;
  min-width: 1.5rem;
  height: 1.5rem;
  line-height: 1.5rem;
}

.p-dialog .p-dialog-content {
  padding: 0;
}
EOF
    
    echo "✅ Index: $INDEX_DIR (قائمة بسيطة - مع أعمدة من Swagger)"
}

# =========================
# دالة إضافية لتصحيح الأخطاء في الملفات المولدة
# =========================
fix_generated_files() {
  echo "🔧 تصحيح الأخطاء في الملفات المولدة..."
  
  # تصحيح ملف form.tsx
  if [ -f "$OPERATION_DIR/components/form.tsx" ]; then
    # استبدال المتغيرات بشكل صحيح
    sed -i "s/\\\${SCREEN_NAME}/${SCREEN_NAME}/g" "$OPERATION_DIR/components/form.tsx"
    sed -i "s/\\\${LOWER_SCREEN}/${LOWER_SCREEN}/g" "$OPERATION_DIR/components/form.tsx"
    sed -i "s/\\\$\\{SCREEN_NAME\\}/${SCREEN_NAME}/g" "$OPERATION_DIR/components/form.tsx"
    sed -i "s/\\\$\\{LOWER_SCREEN\\}/${LOWER_SCREEN}/g" "$OPERATION_DIR/components/form.tsx"
    
    # إزالة أي متغيرات غير مستبدلة
    sed -i "s/\\${SCREEN_NAME}/${SCREEN_NAME}/g" "$OPERATION_DIR/components/form.tsx"
    sed -i "s/\\${LOWER_SCREEN}/${LOWER_SCREEN}/g" "$OPERATION_DIR/components/form.tsx"
    
    echo "✅ تم تصحيح ملف form.tsx"
  fi
  
  # تصحيح ملف route.tsx في الفهرس
  if [ -f "$INDEX_DIR/route.tsx" ]; then
    sed -i "s/\\\${SCREEN_NAME}/${SCREEN_NAME}/g" "$INDEX_DIR/route.tsx"
    sed -i "s/\\\$\\{SCREEN_NAME\\}/${SCREEN_NAME}/g" "$INDEX_DIR/route.tsx"
    sed -i "s/\\${SCREEN_NAME}/${SCREEN_NAME}/g" "$INDEX_DIR/route.tsx"
    echo "✅ تم تصحيح ملف index route.tsx"
  fi
}

# =========================
# إنشاء ملف README
# =========================
create_readme_file() {
  echo "📖 إنشاء ملف README..."
  local README_PATH="${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}/README.md"
  
  cat > "$README_PATH" << EOF
# ${SCREEN_NAME} - دليل الاستخدام

## نظرة عامة
تم إنشاء شاشات ${SCREEN_NAME} باستخدام السكربت المطور. تحتوي على الأنواع التالية:

## أنواع الشاشات المتاحة

### 1. Index View (شاشة قائمة بسيطة)
- **المسار**: \`_shell._${LOWER_MODULE}.${SCREEN_NAME}._index\`
- **الاستخدام**: لعرض قائمة بالعناصر مع إمكانيات البحث والتصفية
- **الميزات**:
  - جدول بيانات متقدم مع دعم التمرير الافتراضي
  - فلاتر متقدمة مع إمكانية حفظ الفلاتر المخصصة
  - خيارات تصدير البيانات (CSV, Excel, PDF)
  - دعم الاختيار المتعدد والحذف الجماعي
  - عرض تفاصيل العناصر في صفحة منفصلة

### 2. Operation View (شاشة عملية)
- **المسار**: \`_shell._${LOWER_MODULE}.${SCREEN_NAME}.\$operation.(\$id)._index\`
- **الاستخدام**: لإضافة وتعديل العناصر
- **الميزات**:
  - فورم متقدم باستخدام PrimeReact
  - دعم أنواع الحقول المختلفة (نصوص، أرقام، تواريخ، قوائم منسدلة)
  - دعم Foreign Keys مع خدمات مدمجة
  - تحقق من صحة البيانات
  - واجهة مستخدم متجاوبة

## الملفات المولدة

### Services
- \`${SERVICES_PATH}\`: خدمة API للتعامل مع البيانات

### Types
- \`${TYPES_PATH}\`: تعريفات TypeScript للبيانات

### Components
- \`components/form.tsx\`: مكون النموذج

## كيفية التخصيص

### 1. إضافة حقول جديدة
قم بتعديل ملف \`schema.generated.ts\` في مجلد \`_shared\` لإضافة حقول جديدة.

### 2. تخصيص الخدمة
قم بتعديل ملف \`${SERVICES_PATH}\` لإضافة عمليات جديدة.

### 3. تعديل شاشة القائمة
قم بتعديل ملف \`_index/route.tsx\` لتخصيص عرض الجدول والأعمدة.

## الأذونات المطلوبة
تتطلب الشاشات الأذونات التالية:
- \`enter\`: للدخول للشاشة
- \`view\`: لعرض البيانات
- \`create\`: لإضافة عناصر جديدة
- \`edit\`: لتعديل العناصر
- \`delete\`: لحذف العناصر

## ملاحظات مهمة
1. تأكد من تحديث ملف \`routes.ts\` لإضافة المسارات الجديدة
2. أضف الترجمات المطلوبة في ملفات \`locales/\`
3. اختبر جميع العمليات قبل النشر
4. راجع الأذونات والأمان

## الدعم
للحصول على المساعدة أو الإبلاغ عن مشاكل، يرجى التواصل مع فريق التطوير.
EOF
  echo "✅ README: $README_PATH"
}

# =========================
# التنفيذ الرئيسي
# =========================
if [ "$DO_CLEAN" -eq 1 ]; then
  clean_everything
else
  # على الأقل نحذف مجلدات الشاشات قبل إعادة البناء
  safe_rm_dir "$INDEX_DIR"
  safe_rm_dir "$OPERATION_DIR"
  safe_rm_dir "$DETAILS_DIR"
fi

echo "[TRACE] جلب ملف Swagger..."
fetch_swagger_file

echo "[TRACE] بدء اختبار Swagger"
test_swagger_extraction

echo "[TRACE] بدء create_shared_schema"
create_shared_schema

echo "[TRACE] بدء create_types_file"
create_types_file

echo "[TRACE] بدء create_service_file"
create_service_file

update_types_index
update_services_index


echo "[TRACE] بدء إنشاء الشاشة من النوع: $MODE"
case "$MODE" in
  index) create_index_route ;;
  operation) create_operation_screen ;;
  both) 
    create_index_route
    create_operation_screen
    ;;
  all)
    create_index_route
    create_operation_screen
    ;;
  *) echo "⚠️ نوع الشاشة غير معروف: $MODE - استخدام الوضع both افتراضيًا"; 
    create_index_route
    create_operation_screen
    ;;
esac

echo "[TRACE] انتهاء إنشاء الشاشة"
rm -rf "$TMP_DIR"

echo ""
echo "🎉 تم الإنشاء بنجاح!"
echo ""
echo "📋 ملخص ما تم إنشاؤه:"
echo "  ✅ Types: $TYPES_PATH"
echo "  ✅ Service: $SERVICES_PATH (مع خدمات Foreign Keys)"
echo "  ✅ Shared Schema: $SHARED_DIR/schema.generated.ts (مع Foreign Keys)"
echo "  ✅ README: ${BASE_ROUTES}/_shell._${LOWER_MODULE}.${SCREEN_NAME}/README.md"
echo "  ✅ Routes: app/routes.ts (تم تحديثه)"
case "$MODE" in
  index) echo "  ✅ Index Screen: $INDEX_DIR (قائمة بسيطة)" ;;
  operation) echo "  ✅ Operation Screen: $OPERATION_DIR (مع خدمات Foreign Keys وتنظيم الحقول)" ;;
  both) 
    echo "  ✅ Index Screen: $INDEX_DIR (قائمة بسيطة)"
    echo "  ✅ Operation Screen: $OPERATION_DIR (مع خدمات Foreign Keys وتنظيم الحقول)"
    ;;
  all)
    echo "  ✅ Index Screen: $INDEX_DIR (قائمة بسيطة)"
    echo "  ✅ Operation Screen: $OPERATION_DIR (مع خدمات Foreign Keys وتنظيم الحقول)"
    ;;
esac

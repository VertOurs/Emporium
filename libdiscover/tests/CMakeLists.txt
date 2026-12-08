ecm_add_test(CategoriesTest.cpp TEST_NAME CategoriesTest LINK_LIBRARIES Qt::Test Qt::Gui Discover::Common)
# Emporium (2026)
ecm_add_test(DuplicateKeyTest.cpp TEST_NAME DuplicateKeyTest LINK_LIBRARIES Qt::Test Qt::Gui Discover::Common)
target_compile_definitions(DuplicateKeyTest PRIVATE SAME_APPLICATIONS_FILE="${CMAKE_SOURCE_DIR}/libdiscover/data/emporium-same-applications.txt")

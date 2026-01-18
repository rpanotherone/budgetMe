// app/screens/Categories.tsx
import { Ionicons } from "@expo/vector-icons";
import { useFocusEffect } from "@react-navigation/native";
import { useRouter } from "expo-router";
import React, { useCallback, useEffect, useState } from "react";
import {
  Alert,
  FlatList,
  ListRenderItem,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import ActionModal from "../components/ActionModal";
import Card from "../components/Card";
import { Category } from "../data/categoriesData";
import { deleteCategory, getCategories } from "../logic/categoryLogic";


export default function Categories() {
  const [categories, setCategories] = useState<Category[]>([]);
  const [menuVisible, setMenuVisible] = useState(false);
  const [selectedCategory, setSelectedCategory] = useState<Category | null>(null);
  const router = useRouter();

  // Load categories on first mount
  useEffect(() => {
    setCategories(getCategories());
  }, []);

  // Refresh categories whenever screen is focused
  useFocusEffect(
    useCallback(() => {
      setCategories(getCategories());
    }, [])
  );

  const handleEdit = () => {
    if (selectedCategory) {
      setMenuVisible(false);
      router.push({
        pathname: "/screens/CategoryForm",
        params: { id: selectedCategory.id },
      });
    }
  };

  const handleDelete = () => {
    if (selectedCategory) {
      Alert.alert(
        "Delete Category",
        `Are you sure you want to delete "${selectedCategory.name}"?`,
        [
          { text: "Cancel", style: "cancel" },
          {
            text: "Delete",
            style: "destructive",
            onPress: () => {
              deleteCategory(selectedCategory.id);   // 🔑 remove from global
              setCategories(getCategories());        // 🔑 refresh UI
              setMenuVisible(false);
            },
          },
        ]
      );
    }
  };

  const renderItem: ListRenderItem<Category | any> = ({ item }) => (
    <TouchableOpacity
      style={styles.cardWrapper}
      onLongPress={() => {
        if (item.id !== "add") {
          setSelectedCategory(item);
          setMenuVisible(true);
        }
      }}
      onPress={() => {
        if (item.id === "add") {
          router.push("/screens/CategoryForm");
        }
      }}
    >
      <Card>
        {item.id === "add" ? (
          <View style={styles.addContainer}>
            <Ionicons name="add-circle-outline" size={40} color="#2ecc71" />
            <Text style={styles.cardTitle}>Add New</Text>
          </View>
        ) : (
          <View style={styles.categoryContainer}>
            <Ionicons name={item.icon as any} size={28} color="#333" />
            <Text style={styles.cardTitle}>{item.name}</Text>
          </View>
        )}
      </Card>
    </TouchableOpacity>
  );

  return (
    <View style={styles.container}>
      <FlatList
        data={[
          ...categories,
          {
            id: "add",
            name: "Add New",
            type: "",
            icon: "add",
            createdOn: new Date(9999, 0, 1),
          },
        ]}
        renderItem={renderItem}
        keyExtractor={(item) => item.id.toString()}
        numColumns={2}
        columnWrapperStyle={styles.row}
        showsVerticalScrollIndicator={false}
      />

      {/* Reusable Action Modal */}
      <ActionModal
        visible={menuVisible}
        onClose={() => setMenuVisible(false)}
        actions={[
          {
            label: "Edit",
            icon: "create-outline",
            onPress: handleEdit,
          },
          {
            label: "Delete",
            icon: "trash-outline",
            color: "red",
            onPress: handleDelete,
          },
        ]}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: "#fff",
    padding: 12,
  },
  row: {
    justifyContent: "space-between",
    marginBottom: 12,
  },
  cardWrapper: {
    flex: 1,
    marginHorizontal: 6,
  },
  cardTitle: {
    fontSize: 16,
    fontWeight: "600",
    color: "#333",
    marginTop: 8,
    textAlign: "center",
  },
  categoryContainer: {
    justifyContent: "center",
    alignItems: "center",
    paddingVertical: 16,
  },
  addContainer: {
    justifyContent: "center",
    alignItems: "center",
    paddingVertical: 16,
  },
});

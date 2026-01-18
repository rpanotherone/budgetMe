import React from "react";
import { View, StyleSheet, Text, TouchableOpacity } from "react-native";
import { useRouter } from "expo-router";
import Card from "../components/Card";
import { homeData } from "../data/homeData";

export default function Home() {
    const router = useRouter();

    return (
        <View style={styles.container}>
            <View style={styles.grid}>
                {homeData.items.map((item) => (
                    <TouchableOpacity
                        key={item.id}
                        style={styles.gridItem}
                        onPress={() => router.push(item.route)}
                    >
                        <Card backgroundColor={item.color}>
                            <Text style={styles.cardTitle}>{item.name}</Text>
                        </Card>
                    </TouchableOpacity>
                ))}
            </View>
        </View>
    );
}

const styles = StyleSheet.create({
    container: {
        flex: 1,
        backgroundColor: "#fff",
        padding: 16,
    },
    grid: {
        flexDirection: "row",
        flexWrap: "wrap",
        justifyContent: "space-between",
    },
    gridItem: {
        width: "48%", 
        marginBottom: 16,
    },
    cardTitle: {
        fontSize: 18,
        fontWeight: "600",
        color: "#333",
        textAlign: "center",
    },
});
